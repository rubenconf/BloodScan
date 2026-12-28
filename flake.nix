{
  description = "BloodScan: TCP port scanner written in Blood (development environment)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    let
      bloodVersion = "0.0.26";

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
    in
    {
      packages = forAllSystems (
        pkgs: archive: {
          blood = mkBlood pkgs archive;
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
            // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
              # The system libLLVM is incompatible with the glibc from nixpkgs.
              BLOOD_LIBLLVM = "${pkgs.lib.getLib pkgs.llvmPackages.libllvm}/lib/libLLVM.so";
            }
          );
        }
      );

      formatter = forAllSystems (pkgs: _: pkgs.nixfmt);
    };
}
