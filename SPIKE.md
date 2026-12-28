# Spike: Blood 0.0.26

Checked on Linux x86-64. "Tested" means run in a throwaway program against localhost or Blood's simulated network. "Signature" means only the API or type check was confirmed.

## What exists

| Need | API | Status |
|---|---|---|
| Non-blocking connect | `std.sys.Net.connect_start` / `connect_finish` | Tested, IPv4 and IPv6 |
| Connect deadline | `std.sys.Poll.wait` with a timeout | Tested in simulation |
| Bounded reads | Non-blocking socket, `Poll.wait`, `Net.recv_upto` | Tested with a silent service |
| Closed ports | `connect_finish` fails with `Other(111)` (`ECONNREFUSED`) | Tested |
| Fake network | `std.sim.SimNet`, `SimPoll`, `SimClock`, with fault injection | Tested: open, closed, timed out |
| DNS | `std.sys.Dns.resolve`; `Dns.Memory` for tests | Signature |
| Addresses | `std.sys.IpAddr`, `SocketAddr` | Tested on loopback |
| Task scopes | `scope`, `fork`, `with_timeout` | Signature |
| CLI, JSON | `cli`, `std.json` | CLI tested, JSON signature |
| MCP over stdio | `mcp.stdio` package (early) | Signature |

The engine will use one poll loop with many sockets, not a task per port. Sockets are linear values, so the compiler rejects code that forgets to close one.

## Gaps

| Gap | Workaround |
|---|---|
| `Signals` (Ctrl-C) requires the `.Process` capability | Grant it to the CLI package only |
| Arguments and `NO_COLOR` require `.Env` | Grant it to the CLI package only |
| Reading the file-descriptor limit requires FFI | Cap the batch size and shrink it on `EMFILE` |
| `Dns.resolve` takes no timeout | Test blocking behaviour in Milestone 2 |
| TLS is unaudited, and I found no way to skip certificate verification | Decide in Milestone 3; until then report TLS without certificate details |
| Binaries built in the Nix shell depend on `/nix/store` | Build releases outside Nix |

## Capabilities

| Package | Caps |
|---|---|
| `core` | none |
| `engine` | none; the caller supplies Net, Poll and Clock |
| `stab` (CLI) | Net, Clock, Stdio, Fs, Env, Process |

## Decisions needed

1. **Ctrl-C.** `.Process` also permits starting programs. Recommended: accept it in the CLI package and never call the process API. Without it, Ctrl-C cannot print partial results.
2. **Top 1000 ports.** The well-known ranking comes from Nmap's data, which is not MIT-licensed. Recommended: write our own list from the IANA registry and common service defaults.
3. **Exit codes.** Recommended: add 4 for permission errors and 5 for unreachable networks.
4. **Slow profile.** Recommended: name it `gentle`, not `stealth`, since evasion is out of scope.
