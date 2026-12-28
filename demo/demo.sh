#!/bin/sh
# Scans servers this script starts on localhost.
# Record it with: asciinema rec --window-size 80x13 -c "demo/demo.sh ./stab" demo.cast
set -eu

stab=$(realpath "${1:-./stab}")
python3 "$(dirname "$(realpath "$0")")/servers.py" &
trap 'kill $! 2>/dev/null || true' EXIT
sleep 1

printf '$ stab scan localhost -p 2222,2525,8080\n'
sleep 1
"$stab" scan localhost -p 2222,2525,8080
sleep 1
