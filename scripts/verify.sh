#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOL4D="/Applications/4D 21.3 LTS (100719)/tool4d.app/Contents/MacOS/tool4d"
PROJECT_FILE="$ROOT_DIR/Project/TideWorks.4DProject"
SCRATCH_DIR="$ROOT_DIR/.verify_scratch"
DATA_FILE="$SCRATCH_DIR/TideWorksVerify.4DD"

echo "=== [1/5] Validating catalog.4DCatalog DTD & UUID uniqueness ==="
xmllint --noout --nonet --dtdvalid "$ROOT_DIR/.agents/schemas/4dcatalog/base.dtd" "$ROOT_DIR/Project/Sources/catalog.4DCatalog"
python3 "$ROOT_DIR/.agents/skills/4dcatalog/scripts/check_catalog_uuids.py" "$ROOT_DIR/Project/Sources/catalog.4DCatalog"

echo "=== [2/5] Validating all .4DForm definitions & documented rules ==="
python3 "$ROOT_DIR/.agents/skills/4dform/scripts/check_documented_rules.py" \
  "$ROOT_DIR/Project/Sources/Forms/Shell" \
  "$ROOT_DIR/Project/Sources/Forms/PrintInvoice" \
  "$ROOT_DIR/Project/Sources/Forms/PrintWorkOrder" \
  "$ROOT_DIR/Project/Sources/Forms/PrintBerthPlan" \
  "$ROOT_DIR/Project/Sources/Forms/PrintSafetyReport"
for f in "$ROOT_DIR"/Project/Sources/Forms/*/form.4DForm; do
  python3 "$ROOT_DIR/.agents/skills/4dform/scripts/form_audit.py" "$f"
done

echo "=== [3/5] Preparing clean scratch datafile & running headless Compile project ==="
rm -rf "$SCRATCH_DIR"
mkdir -p "$SCRATCH_DIR" "$ROOT_DIR/docs/evidence"

"$TOOL4D" \
  --project "$PROJECT_FILE" \
  --data "$DATA_FILE" \
  --create-data \
  --skip-onstartup \
  --dataless \
  --startup-method="COMPILE_Check"

python3 - <<'PY' "$ROOT_DIR/docs/evidence/compile.json"
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    res = json.load(f)
print(f"Compile success={res['success']}, errors={res['errorCount']}, warnings={res['warningCount']}")
if not res["success"] or res["errorCount"] > 0:
    for err in res.get("errors", []):
        if err.get("isError"):
            print("  ERROR:", err)
    sys.exit(1)
PY

echo "=== [4/5] Running headless acceptance test suite (TEST_Run) on scratch .4DD ==="
"$TOOL4D" \
  --project "$PROJECT_FILE" \
  --data "$DATA_FILE" \
  --create-data \
  --skip-onstartup \
  --startup-method="TEST_Run"

python3 - <<'PY' "$ROOT_DIR/docs/evidence/acceptance-results.json"
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    res = json.load(f)
print(f"Acceptance allPassed={res['allPassed']} ({res['passedAssertions']}/{res['totalAssertions']}) in {res['durationMs']}ms")
for a in res["assertions"]:
    mark = "PASS" if a["passed"] else "FAIL"
    print(f"  [{mark}] {a['id']}: {a['name']} -> {a['detail']}")
if not res["allPassed"]:
    sys.exit(1)
PY

echo "=== [5/5] Reopening same .4DD in fresh process to verify persistence (TEST_Reopen) ==="
"$TOOL4D" \
  --project "$PROJECT_FILE" \
  --data "$DATA_FILE" \
  --skip-onstartup \
  --startup-method="TEST_Reopen"

python3 - <<'PY' "$ROOT_DIR/docs/evidence/persistence-results.json"
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    res = json.load(f)
print(f"Persistence allPassed={res['allPassed']} ({res['passedChecks']}/{res['totalChecks']})")
for c in res["checks"]:
    mark = "PASS" if c["passed"] else "FAIL"
    print(f"  [{mark}] {c['id']}: {c['name']}")
if not res["allPassed"]:
    sys.exit(1)
PY

rm -rf "$SCRATCH_DIR"
echo "=== ALL VERIFICATION GATES PASSED ==="
