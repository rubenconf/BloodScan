# BloodScan

A TCP port scanner written in [Blood](https://github.com/anomalyco/blood). The command is `stab`: Scan Targets And Banners.

> **Only scan systems you own or are explicitly authorised to test.**

Status: early development. Scanning is not implemented yet. See [SPIKE.md](SPIKE.md) for the technical groundwork.

## Development

Requires [Nix](https://nixos.org/download/) with flakes enabled. The flake provides Blood 0.0.26 and Clang.

```sh
nix develop
blood check
blood test
blood build stab.main -o stab
```

## Credits

The workflow is inspired by [RustScan](https://github.com/bee-san/RustScan). BloodScan shares no code with it.

## Licence

[MIT](LICENSE)
