# Changelog

## Unreleased

- `stab TARGET` is short for `stab scan TARGET`.
- Higher limits: 4,500 open connections and 50,000 new connections per second. The defaults are unchanged.
- The `ctf` profile opens 4,500 connections at 25,000 per second and gives up on silent ports sooner.
- Services are identified while the scan goes on.
- SSH servers that send data right after their version no longer delay the scan or go unnamed.

## 0.1.0

- Project skeleton, Nix development shell and CI.
- `stab scan`: TCP connect scanning of IPv4 and IPv6 addresses, with text and JSON output.
- Port selection with `-p`, `--top`, `--all` and `--exclude-ports`.
- Hostnames, CIDR ranges and `--targets-file`.
- Profiles, retries, adaptive batch size and timeout, and partial results on Ctrl-C.
- `bench/race.py`, which compares `stab` with RustScan and Nmap.
- Service detection with evidence and confidence, and `--no-fingerprint`.
- `stab diff` and `stab scan --diff`.
- NDJSON and SARIF output, and `--output`.
- `stab mcp`: an MCP server with one scan tool, limited to this machine unless `--allow` is given.
- Demo script.
- Nix package: `nix run` and `nix profile install`.
- Text output is a PORT / STATE / SERVICE / VERSION table, with `--plain` (or `--accessible`) and `NO_COLOR` for undecorated text.
- Release packages: `.deb` and static `.tar.gz` for Linux x86-64.
