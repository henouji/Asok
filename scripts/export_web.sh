#!/usr/bin/env bash
# Import, export the Web preset, gzip the big files. Fails on any ERROR line.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/web
LOG=build/export.log
godot --headless --path . --import > "$LOG" 2>&1 || true
godot --headless --path . --export-release Web build/web/index.html >> "$LOG" 2>&1
if grep -q "ERROR" "$LOG"; then
	echo "export log has ERROR lines:"; grep "ERROR" "$LOG"; exit 1
fi
for f in build/web/*.wasm build/web/*.pck build/web/*.js; do
	gzip -k -9 -f "$f"
done
ls -l build/web
echo "export ok"
