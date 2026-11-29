#!/usr/bin/env bash
set -euo pipefail
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
raco loom new "$dir/app"
cd "$dir/app"
raco loom verify --json > result.json
python3 - <<'PY'
import json
r=json.load(open("result.json"))
assert r["schema_version"] == 1 and r["passed"] is True
assert len(r["checks"]) == 1 and r["checks"][0]["check"] == "raco loom test"
assert r["checks"][0]["passed"] is True
PY
printf '\n(module+ test (error (quote test) "intentional failure"))\n' >> app.rkt
if raco loom verify --json > result.json; then exit 1; fi
python3 - <<'PY'
import json
r=json.load(open("result.json"))
assert r["passed"] is False and r["checks"][0]["passed"] is False
PY
printf '%s\n' '#hash((version . 1) (checks . ("raco loom migrate")))' > loom-acceptance.rktd
if raco loom verify --json; then exit 1; fi
