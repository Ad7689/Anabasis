#!/bin/sh
# Runs every check in parallel. Usage: sh tests/run_all.sh [godot console executable]
cd "$(dirname "$0")/.." || exit 1
godot=${1:-${GODOT:-$HOME/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe}}
shards=${SHARDS:-12}
logs=$(mktemp -d)
for k in 0 1 2 3; do "$godot" --headless --path . -s tests/rules_test.gd -- $k/4 > "$logs/rules$k" 2>&1 & done
i=0
while [ $i -lt "$shards" ]; do
  "$godot" --headless --path . -s tests/parity_trace.gd -- $i/"$shards" > "$logs/parity$i" 2>&1 &
  i=$((i+1))
done
wait
cat "$logs"/* | tr -d '\r' | grep -v '^Godot Engine\|^$' > "$logs/all"
grep -v 'fights match' "$logs/all"
awk '/fights match/ {a+=$1; b+=$3} END {print a+0 " of " b+0 " fights match the original"; exit !(b>0 && a==b)}' "$logs/all" && ! grep -q 'FAILED\|MISMATCH\|ERROR\|disagree' "$logs/all" && [ "$(grep -c 'fights match' "$logs/all")" = "$shards" ] && [ "$(grep -c 'rule checks passed' "$logs/all")" = 4 ]
code=$?
rm -r "$logs"
exit $code
