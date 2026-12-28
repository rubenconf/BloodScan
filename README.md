# BloodScan

A TCP port scanner written in [Blood](https://github.com/anomalyco/blood). The command is `stab`: Scan Targets And Banners.

> **Only scan systems you own or are explicitly authorised to test.**

Status: early development. `stab` finds open TCP ports and identifies common services. Scan comparison is not implemented yet.

## Usage

```sh
stab scan localhost                       # 1000 common ports
stab scan 192.168.1.0/28 -p 22,8000-8100
stab scan --targets-file lab.txt --all --json
```

Results go to stdout; the warning and effective settings go to stderr. Run `stab scan --help` for all options.

| Profile | Open at once | Per second | Timeout | Retries |
|---|---|---|---|---|
| `careful` (default) | 100 | 500 | 1500 ms | 1 |
| `ctf` | 900 | 5000 | 1000 ms | 1 |
| `gentle` | 10 | 20 | 3000 ms | 2 |

`--batch`, `--rate`, `--timeout` and `--retries` override the profile. The batch size and timeout adapt below these limits when a network drops packets or answers quickly.

Limits per run: 256 targets, 1,000,000 probes, 900 open connections, 10,000 new connections per second.

A hostname with several addresses is scanned on the first one that answers. Ctrl-C stops new connections and prints partial results; a second Ctrl-C does not wait for open ones.

| Exit code | Meaning |
|---|---|
| 0 | Every target was scanned |
| 1 | Partial scan |
| 2 | Usage error |
| 3 | A hostname could not be resolved |
| 4 | Permission denied |
| 5 | Network unreachable |
| 6 | Other scan failure |

## Service detection

`stab` first listens for a greeting, then sends small, harmless requests. It recognises SSH, SMTP, FTP, POP3, IMAP, MySQL, HTTP, TLS, Redis, PostgreSQL and DNS. It never sends credentials.

- Each request uses its own connection, reads at most 2 KiB, and stops at the timeout.
- A port that matches no rule is reported as `unknown`, not guessed from its number.
- JSON output includes the matching rule, a confidence level and the escaped answer.
- TLS services are named `tls`. `stab` does not decrypt anything, so it shows neither the certificate nor the protocol inside.

Use `--no-fingerprint` to skip this step.

## Port list

The default port list is our own: common service defaults, then ports from the [IANA registry](https://www.iana.org/assignments/service-names-port-numbers) (CC0). `tools/top_ports.py` generates it.

## Development

Requires [Nix](https://nixos.org/download/) with flakes enabled. The flake provides Blood 0.0.26 and Clang.

```sh
nix develop
blood check
blood test
blood build stab.main -o stab
```

Benchmark results are in [BENCHMARKS.md](BENCHMARKS.md); run `python3 bench/bench.py ./stab` to reproduce them.

See [SPIKE.md](SPIKE.md) for what Blood provides and its gaps.

## Credits

The workflow is inspired by [RustScan](https://github.com/bee-san/RustScan). BloodScan shares no code with it.

## Licence

[MIT](LICENSE)
