First release of BloodScan. The command is `stab`.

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
