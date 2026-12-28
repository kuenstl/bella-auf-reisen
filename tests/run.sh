#!/bin/sh
# Runs every check. Usage: GODOT=/path/to/godot tests/run.sh [screenshot folder]
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
OUT=${1:-build/shots}
mkdir -p "$OUT"
python3 tools/validate_content.py || exit 1
timeout 180 "$GODOT" --headless --path . --import > "$OUT/import.log" 2>&1
if grep -E "SCRIPT ERROR" -A1 "$OUT/import.log"; then exit 1; fi
timeout 60 "$GODOT" --headless --path . res://tests/unit.tscn > "$OUT/unit.log" 2>&1 || failed=1
grep -E "FAIL|checks|SCRIPT ERROR" -A1 "$OUT/unit.log"
grep -q " 0 failed" "$OUT/unit.log" || { echo "unit checks FAILED"; failed=1; }
for land in ${LANDS:-wien steiermark kaernten salzburg}; do
	for level in 1 2 3; do
		timeout 240 xvfb-run -a -s "-screen 0 1920x1200x24" "$GODOT" --path . --audio-driver Dummy --resolution 1920x1200 \
			--fixed-fps 60 res://tests/playthrough.tscn -- land=$land level=$level out="$OUT" > "$OUT/$land$level.log" 2>&1 &
	done
	wait
	for level in 1 2 3; do
		grep -E "SCRIPT ERROR|PROBLEM" -A2 "$OUT/$land$level.log" && failed=1
		grep " 0 problems" "$OUT/$land$level.log" || { echo "$land level $level FAILED"; failed=1; }
	done
done
exit ${failed:-0}
