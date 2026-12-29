`stab localhost` now works: `scan` can be left out.

- Much faster `ctf` profile: all 65,535 ports with services in 2.6 s when the others are closed and 5.5 s when they are filtered, in our lab. See the [method and full results](https://github.com/rubenconf/BloodScan/blob/main/bench/RACES.md).
- Services are identified while the scan goes on.
- Higher limits for explicit options: 4,500 open connections and 50,000 per second. The default profile is as careful as before.
- SSH servers that send data right after their version are now identified without a delay.

`ctf` gives up on silent ports sooner than before, so it can report a very slow port as filtered. Use the default profile when that matters.

## What it does

- Finds open TCP ports on hosts and ranges, over IPv4 and IPv6.
- Identifies SSH, HTTP, TLS, SMTP, FTP, POP3, IMAP, MySQL, PostgreSQL, Redis and DNS.
- Compares scans and shows what opened, closed or changed.
- Writes text, JSON, NDJSON and SARIF.
- Includes an MCP server for AI agents, limited to the local machine by default.

## Install

Debian and Ubuntu: download `bloodscan_amd64.deb`, then

```sh
sudo apt install ./bloodscan_amd64.deb
```

Any Linux: download `stab-linux-x86_64.tar.gz`, then

```sh
tar xzf stab-linux-x86_64.tar.gz
sudo install stab-*/stab /usr/local/bin/
```

Both are for x86-64 and need no other packages. Check downloads with `sha256sum -c SHA256SUMS`.

This is an early release, written in a pre-alpha language. See the [known limitations](https://github.com/rubenconf/BloodScan/blob/main/docs/reference.md#known-limitations).
