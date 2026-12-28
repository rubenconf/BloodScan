# BloodScan

A TCP port scanner written in [Blood](https://github.com/anomalyco/blood). The command is `stab`: Scan Targets And Banners.

> **Only scan systems you own or are explicitly authorised to test.**

`stab` finds open TCP ports, identifies the services behind them, and shows what changed since the last scan. It is one binary with no Nmap dependency.

![Demo](demo/demo.gif)

Status: early development. Read the [known limitations](#known-limitations) first.

## Install

There are no releases yet. Build from a checkout with [Nix](https://nixos.org/download/) (flakes enabled):

```sh
nix develop -c blood build stab.main -o stab
./stab --help
```

The flake pins Blood 0.0.26 and Clang. Only Linux x86-64 has been tested; the flake also defines Linux ARM64 and macOS ARM64.

## Usage

```sh
stab scan localhost                       # 1000 common ports
stab scan 192.168.1.0/28 -p 22,8000-8100
stab scan --targets-file lab.txt --all --json
```

Output is text by default, or `--json`, `--ndjson` or `--sarif`. Results go to stdout, or to a file with `--output`; the warning and effective settings go to stderr. Run `stab scan --help` for all options.

```
localhost (127.0.0.1)
PORT       STATE  SERVICE  VERSION
2222/tcp   open   ssh      OpenSSH_9.6
8080/tcp   open   http     demo/1.0
2 open, 0 closed, 0 filtered
```

On a terminal, text output adds a little personality. `--plain`, `--accessible`, `NO_COLOR`, a pipe or `--output` turns it off, and JSON, NDJSON and SARIF never have it. Scripts should read the machine formats.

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
| 0 | Every target was scanned, with no changes when comparing |
| 1 | Partial scan, or changes found when comparing |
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

## Comparing scans

```sh
stab scan localhost --json --output before.json
stab scan localhost --diff before.json
stab diff before.json after.json
```

```
closed   web.test 21/tcp  ftp ready
changed  web.test 22/tcp  ssh OpenSSH_9.6 -> ssh OpenSSH_9.7
opened   web.test 443/tcp  tls TLS 1.3
```

- Only targets and ports covered by both scans are compared.
- Services are compared by name and version. The raw answer is used only for unknown services, because it often contains dates or random values.
- `closed` means the port no longer accepts connections; it may be filtered.
- Ports that an unfinished scan may have missed are not reported as changes.

## AI agents (MCP)

`stab mcp` is an [MCP](https://modelcontextprotocol.io) server on stdin and stdout. It offers one tool, `scan`, which takes `targets`, `ports` and `profile`.

```json
{ "mcpServers": { "stab": { "command": "/path/to/stab", "args": ["mcp"] } } }
```

- Agents can scan only this machine by default. Permit other targets with `--allow`, once per hostname, address or range up to `/24`: `"args": ["mcp", "--allow", "192.168.1.0/24"]`. Hostnames must be allowed by name.
- The limits above apply. Only the `careful` and `gentle` profiles are available, and speed cannot be raised.
- The tool cannot read or write files.
- Banners are written by the scanned hosts. The tool description tells the agent not to trust them, but that does not guarantee it.
- One scan runs at a time and cannot be cancelled through MCP. Stopping the server ends it.

## Comparison

| | stab | Nmap | RustScan |
|---|---|---|---|
| Written in | Blood | C, C++, Lua | Rust |
| Service detection | Built in, 11 protocols | Built in, far more protocols | Through Nmap |
| Maturity | Early development | Decades of use | Established |
| Licence | MIT | Nmap Public Source License | GPL-3.0 |

Nmap also does UDP scans, SYN scans, OS detection and scripting; `stab` does none of these. Use Nmap when you need depth or proven results.

## Known limitations

- Blood is pre-alpha, and its MCP package is marked early. Expect bugs and breaking changes.
- TCP connect scans only. They are visible to the target and usually logged.
- TLS services show a version but no certificate, because Blood's TLS library is unaudited and `stab` does not use it.
- FTP, POP3, IMAP, MySQL, Redis, PostgreSQL and DNS detection is tested with sample answers, not real servers.
- Packet loss and slow networks are tested in simulation only.
- Binaries built in the Nix shell depend on `/nix/store`, so they do not run on machines without it.

## Port list

The default port list is our own: common service defaults, then ports from the [IANA registry](https://www.iana.org/assignments/service-names-port-numbers) (CC0). `tools/top_ports.py` generates it.

## Development

```sh
nix develop
blood check
blood test
blood build stab.main -o stab
```

Benchmark results are in [BENCHMARKS.md](BENCHMARKS.md); run `python3 bench/bench.py ./stab` to reproduce them.

`demo/demo.sh` runs the demo above against servers it starts on localhost.

See [SPIKE.md](SPIKE.md) for what Blood provides and its gaps.

## Credits

The workflow is inspired by [RustScan](https://github.com/bee-san/RustScan). BloodScan shares no code with it.

## Licence

[MIT](LICENSE)
