#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP4D="/Applications/4D 21.3 LTS (100719)/4D.app"
TOOL4D="/Applications/4D 21.3 LTS (100719)/tool4d.app/Contents/MacOS/tool4d"
PROJECT="$ROOT/Project/TideWorks.4DProject"
SCRATCH_DIR="$ROOT/.tmp_verify/capture"
DATA="$SCRATCH_DIR/TideWorksCapture.4DD"

rm -rf "$SCRATCH_DIR" "$ROOT/docs/evidence/capture-complete.json" "$ROOT/docs/evidence/capture-run.json"
mkdir -p "$SCRATCH_DIR" "$ROOT/docs/screenshots" "$ROOT/docs/samples" "$ROOT/docs/evidence"

echo "=== [1/3] Pre-creating journaled scratch .4DD via tool4d ==="
"$TOOL4D" \
  --project "$PROJECT" \
  --data "$DATA" \
  --create-data \
  --opening-mode=interpreted \
  --skip-onstartup \
  --startup-method=COMPILE_Check >/dev/null 2>&1

echo "=== [2/3] Launching 4D 21.3 LTS desktop runtime for live APIs, PDFs, and 8 screenshots ==="
open -g -n -a "$APP4D" --args \
  --project "$PROJECT" \
  --data "$DATA" \
  --opening-mode=interpreted \
  --skip-onstartup \
  --startup-method=DEV_Capture

for i in $(seq 1 90); do
  if [[ -f "$ROOT/docs/evidence/capture-complete.json" ]]; then
    break
  fi
  sleep 1
done

if [[ ! -f "$ROOT/docs/evidence/capture-complete.json" ]]; then
  echo "ERROR: DEV_Capture timed out before writing capture-complete.json" >&2
  exit 1
fi

echo "=== [3/3] Flattening PNG alpha channels and verifying captured artifacts ==="
for png in "$ROOT"/docs/screenshots/0[1-7]-*.png; do
  python3 "$ROOT/.agents/skills/4dcli/scripts/flatten_screenshot.py" light "$png"
done
python3 "$ROOT/.agents/skills/4dcli/scripts/flatten_screenshot.py" dark "$ROOT/docs/screenshots/08-harbour-overview-dark.png"

ls -lh "$ROOT/docs/screenshots/"*.png "$ROOT/docs/samples/"*.pdf
rm -rf "$ROOT/.tmp_verify" "$ROOT/Settings"
echo "=== RUNTIME CAPTURE COMPLETE ==="
