{
  description = "BloodScan: TCP port scanner written in Blood";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    let
      bloodVersion = "0.0.26";
      stabVersion = "0.2.0";

      # From SHA256SUMS.txt in the Blood release.
      bloodArchives = {
        x86_64-linux = {
          host = "linux-x86_64";
          sha256 = "48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6";
        };
        aarch64-linux = {
          host = "linux-arm64";
          sha256 = "5dfb7513c951b806aa32caf6c2bfedefd07e509571634624f5f27062ad219870";
        };
        aarch64-darwin = {
          host = "macos-arm64";
          sha256 = "d057a989731a975d68da322a5cee546b72dff5a0553ae9a7df0bf3cdbe2bf028";
        };
      };

      forAllSystems =
        f: nixpkgs.lib.mapAttrs (system: archive: f nixpkgs.legacyPackages.${system} archive) bloodArchives;

      mkBlood =
        pkgs: archive:
        pkgs.stdenv.mkDerivation {
          pname = "blood";
          version = bloodVersion;

          src = pkgs.fetchurl {
            url = "https://github.com/anomalyco/blood/releases/download/v${bloodVersion}/blood-${bloodVersion}-${archive.host}.tar.gz";
            inherit (archive) sha256;
          };

          sourceRoot = ".";

          nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.autoPatchelfHook ];

          dontConfigure = true;
          dontBuild = true;
          dontStrip = true;

          installPhase = ''
            runHook preInstall
            mkdir -p $out/lib/blood $out/bin
            cp -r blood blood-dev std-store share LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt $out/lib/blood/
            chmod +x $out/lib/blood/blood $out/lib/blood/blood-dev
            ln -s $out/lib/blood/blood $out/bin/blood
            ln -s $out/lib/blood/blood-dev $out/bin/blood-dev
            runHook postInstall
          '';

          meta = {
            description = "Compiler and tools for the Blood programming language";
            homepage = "https://github.com/anomalyco/blood";
            platforms = builtins.attrNames bloodArchives;
            sourceProvenance = [ pkgs.lib.sourceTypes.binaryNativeCode ];
            mainProgram = "blood";
          };
        };

      # The system libLLVM is incompatible with the glibc from nixpkgs.
      llvmEnv =
        pkgs:
        pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          BLOOD_LIBLLVM = "${pkgs.lib.getLib pkgs.llvmPackages.libllvm}/lib/libLLVM.so";
        };

      mkStab =
        pkgs: archive:
        let
          blood = mkBlood pkgs archive;
          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [
              ./cli
              ./core
              ./engine
              ./package.lock
              ./workspace.blood
            ];
          };
          dependencies = pkgs.stdenvNoCC.mkDerivation {
            name = "stab-dependencies";
            inherit src;
            nativeBuildInputs = [
              blood
              pkgs.cacert
              pkgs.git
            ];
            BLOOD_TOOLCHAIN_AUTO = "0";
            # The Git clone is left out because its contents vary.
            buildPhase = ''
              HOME=$TMPDIR BLOOD_PKG_CACHE=$TMPDIR/pkgs blood pkg fetch
              mkdir $out
              cp -r $TMPDIR/pkgs/. $out/
              rm -rf $out/git
            '';
            dontInstall = true;
            dontFixup = true;
            outputHashMode = "recursive";
            outputHash = "sha256-1FlwZ/BV0a1R5bNU3ylrcXvFVfhjMsXQdNwOYyw1aWQ=";
          };
          inherit (pkgs.stdenv) hostPlatform;
          # A static binary runs on any Linux distribution.
          target = pkgs.lib.optionalString hostPlatform.isLinux "--target ${hostPlatform.parsed.cpu.name}-linux-musl";
        in
        pkgs.clangStdenv.mkDerivation (
          {
            pname = "stab";
            version = stabVersion;
            inherit src;
            nativeBuildInputs = [
              blood
              pkgs.git
            ];
            BLOOD_TOOLCHAIN_AUTO = "0";
            BLOOD_CC = "${pkgs.clangStdenv.cc}/bin/clang";
            BLOOD_CPU = "generic";
            BLOOD_MUSL_SYSROOT = pkgs.lib.optionalString hostPlatform.isLinux "${pkgs.musl}";
            BLOOD_OFFLINE = "1";
            buildPhase = ''
              export HOME=$TMPDIR BLOOD_PKG_CACHE=$TMPDIR/pkgs
              cp -r ${dependencies} $BLOOD_PKG_CACHE
              chmod -R u+w $BLOOD_PKG_CACHE
              blood build stab.main ${target} -o stab
            '';
            installPhase = "install -Dm755 stab $out/bin/stab";
            meta = {
              description = "TCP port scanner with service detection and scan comparison";
              license = pkgs.lib.licenses.mit;
              mainProgram = "stab";
            };
          }
          // llvmEnv pkgs
        );

      mkRelease =
        pkgs: archive:
        let
          stab = mkStab pkgs archive;
          control = pkgs.writeText "control" ''
            Package: bloodscan
            Version: ${stabVersion}
            Architecture: amd64
            Maintainer: rubenconf <38557563+rubenconf@users.noreply.github.com>
            Section: net
            Priority: optional
            Homepage: https://github.com/rubenconf/BloodScan
            Description: TCP port scanner with service detection
             Finds open TCP ports, identifies common services and shows what
             changed since the last scan. The command is stab.
          '';
        in
        pkgs.runCommand "bloodscan-${stabVersion}" { nativeBuildInputs = [ pkgs.dpkg ]; } ''
          export SOURCE_DATE_EPOCH=315532800
          {
            echo "BloodScan"; echo; cat ${./LICENSE}
            printf '\n\nThe program includes parts of Blood and musl.\n\nBlood\n\n'
            cat ${mkBlood pkgs archive}/lib/blood/{LICENSE,THIRD-PARTY-NOTICES.md}
            printf '\n\nmusl\n\n'
            tar -xOf ${pkgs.musl.src} --wildcards '*/COPYRIGHT'
          } > licences

          mkdir -p $out stab-${stabVersion}
          install -m755 ${stab}/bin/stab stab-${stabVersion}/stab
          install -m644 ${./docs/reference.md} stab-${stabVersion}/reference.md
          install -m644 licences stab-${stabVersion}/LICENSES
          tar --sort=name --mtime=@$SOURCE_DATE_EPOCH --owner=0 --group=0 --numeric-owner \
            -c stab-${stabVersion} | gzip -n > $out/stab-linux-x86_64.tar.gz

          install -Dm755 ${stab}/bin/stab deb/usr/bin/stab
          install -Dm644 licences deb/usr/share/doc/bloodscan/copyright
          install -Dm644 ${control} deb/DEBIAN/control
          dpkg-deb --root-owner-group --build deb $out/bloodscan_amd64.deb

          cd $out && sha256sum *.tar.gz *.deb > SHA256SUMS
        '';
    in
    {
      packages = forAllSystems (
        pkgs: archive:
        {
          default = mkStab pkgs archive;
          blood = mkBlood pkgs archive;
        }
        // nixpkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
          release = mkRelease pkgs archive;
        }
      );

      devShells = forAllSystems (
        pkgs: archive: {
          default = pkgs.mkShell.override { stdenv = pkgs.clangStdenv; } (
            {
              packages = [
                (mkBlood pkgs archive)
                pkgs.git
                pkgs.jq
                pkgs.python3
              ];

              BLOOD_TOOLCHAIN_AUTO = "0";
            }
            // llvmEnv pkgs
          );

          bench = pkgs.mkShellNoCC {
            packages = [
              (mkBlood pkgs archive)
              pkgs.dnsmasq
              pkgs.dropbear
              pkgs.iproute2
              pkgs.nftables
              pkgs.nginx
              pkgs.nmap
              pkgs.openssl
              pkgs.python3
              pkgs.redis
              pkgs.rustscan
              pkgs.time
            ];
          };
        }
      );

      formatter = forAllSystems (pkgs: _: pkgs.nixfmt);
    };
}
