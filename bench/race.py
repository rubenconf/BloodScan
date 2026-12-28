"""Race stab against RustScan and Nmap on an isolated virtual host.

Usage: nix develop .#bench -c podman unshare python3 bench/race.py ./stab

The host is a network namespace on this machine, so no traffic leaves it.
Writes bench/RACES.md.
"""

import argparse
import concurrent.futures
import datetime
import json
import os
import platform
import re
import shutil
import signal
import statistics
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET

ADDRESS = "10.77.0.2"
SERVICES = {22: "ssh", 53: "dns", 80: "http", 443: "https", 6379: "redis", 8080: "http", 50022: "ssh"}
NAMES = {"domain": "dns", "http-proxy": "http"}
FAST = ["--batch", "900", "--rate", "10000"]


class Lab:
    """Two network namespaces joined by a cable with a 1 ms delay."""

    def __init__(self, filtered):
        self.dir = tempfile.mkdtemp(prefix="stab-race-")
        self.processes = []
        self.client = self.start(["unshare", "-n", "sleep", "infinity"]).pid
        self.target = self.start(["unshare", "-n", "sleep", "infinity"]).pid
        time.sleep(0.5)
        self.on(self.client, f"ip link add veth0 type veth peer name veth1 netns {self.target}")
        for pid, link, address in ((self.client, "veth0", "10.77.0.1"), (self.target, "veth1", ADDRESS)):
            self.on(pid, "ip link set lo up")
            self.on(pid, f"ip addr add {address}/24 dev {link}")
            self.on(pid, f"ip link set {link} up")
        self.on(self.target, "tc qdisc add dev veth1 root netem delay 1ms limit 1000000")
        self.serve()
        if filtered:
            ports = ", ".join(map(str, SERVICES))
            self.on(self.target, "nft add table inet lab")
            self.on(self.target, "nft add chain inet lab in { type filter hook input priority 0 ; }")
            self.on(self.target, f"nft add rule inet lab in tcp dport != {{ {ports} }} drop")
        self.wait_ready()

    def start(self, command):
        process = subprocess.Popen(
            command, cwd=self.dir, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
        )
        self.processes.append(process)
        return process

    def on(self, pid, command):
        subprocess.run(["nsenter", "-t", str(pid), "-n", *command.split()], check=True, cwd=self.dir)

    def serve(self):
        quiet = {"cwd": self.dir, "check": True, "capture_output": True}
        subprocess.run(["dropbearkey", "-t", "ed25519", "-f", "key"], **quiet)
        subprocess.run(
            "openssl req -x509 -newkey rsa:2048 -nodes -keyout tls.key -out tls.crt -days 2 -subj /CN=lab".split(), **quiet
        )
        with open(f"{self.dir}/nginx.conf", "w") as f:
            f.write(f"""daemon off; master_process off; user root; pid {self.dir}/nginx.pid; error_log /dev/null;
events {{}}
http {{
  access_log off;
  client_body_temp_path {self.dir}; proxy_temp_path {self.dir}; fastcgi_temp_path {self.dir};
  uwsgi_temp_path {self.dir}; scgi_temp_path {self.dir};
  server {{ listen 80; listen 8080; return 200 "lab"; }}
  server {{ listen 443 ssl; ssl_certificate tls.crt; ssl_certificate_key tls.key; return 200 "lab"; }}
}}""")
        for command in (
            "dropbear -F -r key -P dropbear.pid -p 22 -p 50022",
            f"nginx -e /dev/null -p {self.dir} -c nginx.conf",
            "redis-server --port 6379 --bind 0.0.0.0 --protected-mode no --save ",
            "dnsmasq --keep-in-foreground --conf-file=/dev/null --user=root --no-resolv --no-hosts --pid-file",
        ):
            self.start(["nsenter", "-t", str(self.target), "-n", *command.split(" ")])

    def wait_ready(self):
        check = f"import socket\nfor p in {list(SERVICES)}: socket.create_connection(('{ADDRESS}', p), 1).close()"
        for _ in range(50):
            command = ["nsenter", "-t", str(self.client), "-n", sys.executable, "-c", check]
            if subprocess.run(command, stderr=subprocess.DEVNULL).returncode == 0:
                return
            time.sleep(0.2)
        sys.exit("the lab services did not start")

    def close(self):
        for process in reversed(self.processes):
            process.kill()
            process.wait()
        shutil.rmtree(self.dir)

    def run(self, contender, limit):
        """Run one scan and return its measurements, or None at the time limit."""
        with tempfile.TemporaryDirectory() as work:
            command = [part.replace("XML", f"{work}/nmap.xml") for part in contender["command"]]
            # GNU time forks the scanner, so this script's own memory is not counted.
            measured = ["time", "-o", f"{work}/usage", "-f", "%M %U %S", *command]
            start = time.perf_counter()
            process = subprocess.Popen(
                ["nsenter", "-t", str(self.client), "-n", *measured],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                env={**os.environ, "HOME": work},
                start_new_session=True,
            )
            try:
                output = process.communicate(timeout=limit)[0].decode(errors="replace")
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
                return None
            seconds = time.perf_counter() - start
            with open(f"{work}/usage") as f:
                memory, user, system = f.read().split("\n")[-2].split()
            return seconds, int(memory) / 1024, float(user) + float(system), contender["parse"](output, work)


def stab_result(output, _):
    found = {}
    for entry in json.loads(output)["hosts"][0]["open"]:
        service = entry["service"] or {"name": "unknown", "detail": ""}
        versioned = service["name"] != "tls" and any(c.isdigit() for c in service["detail"])
        found[entry["port"]] = (service["name"], versioned)
    return found


def list_result(output, _):
    ports = re.search(r"\[([\d,]*)\]", output)
    return {int(p): ("unknown", False) for p in ports.group(1).split(",") if p} if ports else {}


def nmap_result(_, work):
    found = {}
    if not os.path.exists(f"{work}/nmap.xml"):
        return found
    for port in ET.parse(f"{work}/nmap.xml").iter("port"):
        if port.find("state").get("state") != "open":
            continue
        service = port.find("service")
        service = {} if service is None else service.attrib
        name = NAMES.get(service.get("name"), service.get("name"))
        if name == "http" and service.get("tunnel") == "ssl":
            name = "https"
        found[int(port.get("portid"))] = (name, "version" in service)
    return found


def contenders(stab):
    def scan(name, *extra):
        return {"name": name, "command": [stab, "scan", ADDRESS, "--all", "--json", *extra], "parse": stab_result, "alone": "never"}

    def other(name, command, parse, alone="when closed"):
        return {"name": name, "command": command.split(), "parse": parse, "alone": alone}

    return {
        "Discovery": [
            scan("stab, default", "--no-fingerprint"),
            scan("stab, ctf profile", "--no-fingerprint", "--profile", "ctf"),
            scan("stab, highest limits", "--no-fingerprint", *FAST),
            other("RustScan", f"rustscan -a {ADDRESS} --scripts none -g", list_result, "always"),
            other("Nmap, no service detection", f"nmap -n -p- -oX XML {ADDRESS}", nmap_result),
        ],
        "Ports and services": [
            scan("stab, default"),
            scan("stab, ctf profile", "--profile", "ctf"),
            scan("stab, highest limits", *FAST),
            other("RustScan, then Nmap -sV", f"rustscan -a {ADDRESS} -- -n -sV -oX XML", nmap_result, "always"),
            other("Nmap -sV", f"nmap -n -p- -sV -oX XML {ADDRESS}", nmap_result),
        ],
    }


def measure(contender, labs, together, limit):
    if together:
        with concurrent.futures.ThreadPoolExecutor() as pool:
            return list(pool.map(lambda lab: lab.run(contender, limit), labs))
    results = []
    for lab in labs:
        results.append(lab.run(contender, limit))
        if results[-1] is None:
            break
    return results


def row(contender, results, services, limit):
    if None in results:
        return f"| {contender['name']} | over {limit} | - | - | - | - |" + (" - | - |" if services else "")
    seconds, memory, cpu, found = zip(*results)
    known = set(SERVICES)
    cells = [
        contender["name"],
        f"{statistics.median(seconds):.1f}",
        f"{min(seconds):.1f}-{max(seconds):.1f}",
        f"{statistics.median(cpu):.1f}",
        f"{max(memory):.0f}",
        f"{sum(len(known - set(f)) for f in found)} / {sum(len(set(f) - known) for f in found)}",
    ]
    if services:
        named = min(sum(SERVICES.get(p) == name for p, (name, _) in f.items()) for f in found)
        versions = min(sum(p in known and v for p, (_, v) in f.items()) for f in found)
        cells += [f"{named} of {len(known)}", f"{versions} of {len(known)}"]
    return "| " + " | ".join(cells) + " |"


def output_of(*command):
    return subprocess.run(command, capture_output=True, text=True).stdout.strip()


def cpu_name():
    with open("/proc/cpuinfo") as f:
        return next(line.split(": ")[1].strip() for line in f if "model name" in line)


def main():
    parser = argparse.ArgumentParser(description="Race stab against RustScan and Nmap.")
    parser.add_argument("stab")
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--limit", type=int, default=300, help="seconds before a scan is stopped")
    parser.add_argument("--output", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "RACES.md"))
    options = parser.parse_args()
    stab = os.path.abspath(options.stab)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("stopped"))
    tables = []
    for filtered in (False, True):
        labs = []
        try:
            for _ in range(options.runs):
                labs.append(Lab(filtered))
            for race, entries in contenders(stab).items():
                services = race != "Discovery"
                lines = [
                    f"### {race}, other ports {'filtered' if filtered else 'closed'}\n",
                    "| Scan | Median s | Range s | CPU s | Peak MiB | Missed / wrong |" + (" Named | Versions |" if services else ""),
                    "|---|---|---|---|---|---|" + ("---|---|" if services else ""),
                ]
                for contender in entries:
                    together = contender["alone"] == "never" or (filtered and contender["alone"] != "always")
                    lines.append(row(contender, measure(contender, labs, together, options.limit), services, options.limit))
                    print(race, "filtered" if filtered else "closed", lines[-1], flush=True)
                tables.append("\n".join(lines))
        finally:
            for lab in labs:
                lab.close()
    with open(options.output, "w") as f:
        f.write(f"""# Races

Generated by `bench/race.py`. All 65,535 ports of one host, {options.runs} runs each.

- Date: {datetime.date.today()}
- Machine: {cpu_name()}, {os.cpu_count()} threads, {platform.system()} {platform.release()}
- stab: {output_of(stab, "--version")}, {output_of("blood", "--version")}
- RustScan: {output_of("rustscan", "--version")}
- Nmap: {output_of("nmap", "--version").splitlines()[0]}

## Method

- The target is a network namespace on the same machine with a 1 ms delay and no packet loss. A real network will give different numbers.
- It runs Dropbear on 22 and 50022, nginx on 80, 443 (TLS) and 8080, Redis on 6379 and dnsmasq on 53.
- Other ports are either closed (they refuse at once) or filtered (they never answer).
- Scans that mostly wait run {options.runs} at a time, each against its own copy of the target: every stab scan, and Nmap on the filtered target. The rest run alone.
- A scan is stopped after {options.limit} seconds.
- RustScan and Nmap use their default speed. RustScan does not detect services itself, so it is given `-sV` to pass to Nmap. Nmap has raw socket access and uses SYN scans; stab and RustScan use full connections.
- "Missed / wrong" is the total over all runs. CPU is the median and memory the highest of any one process.
- "Named" counts services identified correctly and "Versions" those with a version, both from the worst run. stab reports HTTPS only as `tls`, which counts as not named.

## Results

""" + "\n\n".join(tables) + "\n")


main()
