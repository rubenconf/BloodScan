<p align="center">
  <img src="docs/logo.svg" alt="BloodScan logo" width="130">
</p>

<h1 align="center">BloodScan</h1>

`stab` is a TCP port scanner that finds open ports, identifies the services behind them and shows what changed since the last scan. It is a single small program written in [Blood](https://github.com/anomalyco/blood), and it needs neither Nmap nor root.

![Demo](demo/demo.gif)

## Use

```sh
stab localhost                               # 1000 common ports
stab 192.168.1.0/28 -p 22,8000-8100          # a range, chosen ports
stab localhost --all                         # all 65,535 ports
stab localhost --profile gentle              # slower and lighter
```

```
localhost (127.0.0.1)
PORT       STATE  SERVICE  VERSION
2222/tcp   open   ssh      OpenSSH_9.6
8080/tcp   open   http     demo/1.0
2 open, 0 closed, 0 filtered
```

Save a scan and compare it later:

```sh
stab localhost --json --output before.json
stab localhost --diff before.json
```

Results are also available as `--json`, `--ndjson` and `--sarif`. For AI agents, `stab mcp` starts an [MCP](https://modelcontextprotocol.io) server that can scan only this machine unless you pass `--allow`.

See the [reference](docs/reference.md) for profiles, limits, exit codes and MCP setup.

## Speed

All 65,535 ports of one host, finding ports and identifying services:

| | Other ports closed | Other ports filtered |
|---|---|---|
| `stab --profile ctf` | 2.6 s | 5.5 s |
| RustScan, then Nmap `-sV` | 9.8 s | 29.1 s |
| Nmap `-sV` | 8.0 s | 110.2 s |

Median of 5 runs in an isolated lab with a 1 ms delay. RustScan and Nmap ran at their default speed, and they identify more services and versions than `stab`. `stab`'s own default profile is much slower on purpose. [Method and full results](bench/RACES.md)

## Install

Debian and Ubuntu:

```sh
curl -LO https://github.com/rubenconf/BloodScan/releases/latest/download/bloodscan_amd64.deb
sudo apt install ./bloodscan_amd64.deb
```

Any Linux (x86-64):

```sh
curl -L https://github.com/rubenconf/BloodScan/releases/latest/download/stab-linux-x86_64.tar.gz | tar xz
sudo install stab-*/stab /usr/local/bin/
```

[Nix](https://nixos.org/download/) (flakes enabled):

```sh
nix run github:rubenconf/BloodScan -- localhost   # run without installing
nix profile install github:rubenconf/BloodScan    # install the stab command
```

## Development

```sh
nix develop
blood check && blood test
blood build stab.main -o stab
```

## Credits

The workflow is inspired by [RustScan](https://github.com/bee-san/RustScan). BloodScan shares no code with it.

## Licence

[MIT](LICENSE)
