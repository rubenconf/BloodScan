# Reference

## Scanning

`stab TARGET` is short for `stab scan TARGET` and takes the same options. To scan a host named like a command, write `scan`.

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
| `ctf` | 4500 | 25,000 | 1000 ms | 1 |
| `gentle` | 10 | 20 | 3000 ms | 2 |

`--batch`, `--rate`, `--timeout` and `--retries` override the profile. The batch size and timeout adapt below these limits when a network drops packets, answers quickly or runs out of file descriptors.

`ctf` trades some certainty for speed. It gives up on a silent port after a few round trips instead of the full timeout, so a port that answers unusually late can be reported as filtered. It also starts the next service request after 200 ms of silence, without waiting for the previous one to time out.

Limits per run: 256 targets, 1,000,000 probes, 4,500 open connections, 50,000 new connections per second.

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

`stab` identifies open ports while the scan goes on, within the same limits. It first listens for a greeting, then sends small, harmless requests. It recognises SSH, SMTP, FTP, POP3, IMAP, MySQL, HTTP, TLS, Redis, PostgreSQL and DNS. It never sends credentials.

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

## Known limitations

- Blood is pre-alpha, and its MCP package is marked early. Expect bugs and breaking changes.
- TCP connect scans only. They are visible to the target and usually logged.
- TLS services show a version but no certificate, because Blood's TLS library is unaudited and `stab` does not use it.
- FTP, POP3, IMAP, MySQL and PostgreSQL detection is tested with sample answers, not real servers.
- Packet loss and slow networks are tested in simulation only.
- Only Linux x86-64 has been tested. Binaries built with `blood build` in the Nix shell depend on `/nix/store`; use `nix build` for one that runs elsewhere.

## Port list

The default port list is our own: common service defaults, then ports from the [IANA registry](https://www.iana.org/assignments/service-names-port-numbers) (CC0). `tools/top_ports.py` generates it.
