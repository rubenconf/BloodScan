# BloodScan

A TCP port scanner written in [Blood](https://github.com/anomalyco/blood). The command is `stab`: Scan Targets And Banners.

> **Only scan systems you own or are explicitly authorised to test.**

Status: early development. `stab` finds open TCP ports on IPv4 and IPv6 addresses. Hostnames, CIDR ranges and service detection are not implemented yet.

## Usage

```sh
stab scan 127.0.0.1                      # 1000 common ports
stab scan 127.0.0.1 ::1 -p 22,8000-8100
stab scan 127.0.0.1 --all --json
```

Results go to stdout; the warning and effective settings go to stderr. Run `stab scan --help` for all options.

Limits per run: 256 targets, 900 open connections, 10,000 new connections per second.

| Exit code | Meaning |
|---|---|
| 0 | Scan completed |
| 2 | Usage error |
| 4 | Permission denied |
| 5 | Network unreachable |
| 6 | Other scan failure |

The default port list is our own: common service defaults, then ports from the [IANA registry](https://www.iana.org/assignments/service-names-port-numbers) (CC0). `tools/top_ports.py` generates it.

## Development

Requires [Nix](https://nixos.org/download/) with flakes enabled. The flake provides Blood 0.0.26 and Clang.

```sh
nix develop
blood check
blood test
blood build stab.main -o stab
```

See [SPIKE.md](SPIKE.md) for what Blood provides and its gaps.

## Credits

The workflow is inspired by [RustScan](https://github.com/bee-san/RustScan). BloodScan shares no code with it.

## Licence

[MIT](LICENSE)
