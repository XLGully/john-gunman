#!/bin/bash
# Runs the kit test bot headless over example levels in parallel: tools/kitbot.sh 01 04 ...
G="${GODOT:-C:/Users/Euan/Desktop/GAMING/Godot_v4.5.1-stable_win64.exe/Godot_v4.5.1-stable_win64_console.exe}"
cd "$(dirname "$0")/../godot" || exit 1
out=$(mktemp -d)
for n in "$@"; do
  for f in world/kit/levels/$n*.tscn; do
    b=$(basename "$f" .tscn)
    timeout 580 "$G" --headless --path . --fixed-fps 60 -- --kitbot --level=res://$f > "$out/$b.log" 2>&1 &
  done
done
wait
for f in "$out"/*.log; do echo "== $(basename "$f")"; grep -E "KITBOT|SCRIPT ERROR|USER (ERROR|WARNING)" "$f" | cut -c1-420 | head -${LINES_MAX:-25}; done
