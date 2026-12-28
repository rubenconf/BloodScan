#!/bin/sh
# Shows stab against servers this script starts on localhost.
# Record it with: asciinema rec -c "demo/demo.sh ./stab" demo.cast
set -eu

stab=$(realpath "${1:-./stab}")
here=$(dirname "$(realpath "$0")")
work=$(mktemp -d)
cd "$work"

python3 "$here/servers.py" &
servers=$!
trap 'kill $servers 2>/dev/null || true; rm -rf "$work"' EXIT
sleep 1

show() {
    printf '\n$ stab %s\n' "$*"
    sleep 1
    "$stab" "$@" || true
    sleep 2
}

show scan localhost -p 2222,2525,8080
show scan localhost -p 2222,2525,8080 --json --output before.json
kill $servers
wait $servers 2>/dev/null || true
show scan localhost -p 2222,2525,8080 --diff before.json
