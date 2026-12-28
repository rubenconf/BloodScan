<p align="center">
  <img src="docs/logo.svg" alt="BloodScan logo" width="130">
</p>

<h1 align="center">BloodScan</h1>

`stab` is a TCP port scanner that finds open ports, identifies the services behind them and shows what changed since the last scan. It is a single small program written in [Blood](https://github.com/anomalyco/blood), and it needs neither Nmap nor root.

![Demo](demo/demo.gif)

## Install

With [Nix](https://nixos.org/download/) (flakes enabled):

```sh
nix run github:rubenconf/BloodScan -- scan localhost   # run without installing
nix profile install github:rubenconf/BloodScan         # install the stab command
```

## Use

```sh
stab scan localhost                          # 1000 common ports
stab scan 192.168.1.0/28 -p 22,8000-8100     # a range, chosen ports
stab scan localhost --all                    # all 65,535 ports
stab scan localhost --profile gentle         # slower and lighter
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
stab scan localhost --json --output before.json
stab scan localhost --diff before.json
```

Results are also available as `--json`, `--ndjson` and `--sarif`. For AI agents, `stab mcp` starts an [MCP](https://modelcontextprotocol.io) server that can scan only this machine unless you pass `--allow`.

See the [reference](docs/reference.md) for profiles, limits, exit codes and MCP setup.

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
