#!/usr/bin/env bash
set -euo pipefail
dir=$(mktemp -d)
pid=""
cleanup() {
  if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  rm -rf "$dir"
}
trap cleanup EXIT
raco loom new "$dir/app" --fullstack
cd "$dir/app"
for f in app.rkt models.rkt migrations.rkt AGENTS.md loom-acceptance.rktd README.md .gitignore; do test -f "$f"; done
if raco loom new "$dir/app" --fullstack; then echo "existing directory overwritten" >&2; exit 1; fi
raco loom test
test ! -e app.db
raco loom migrate --json > migration.json
raco loom inspect --json > inspect.json
python3 - <<'PY'
import json
assert json.load(open("migration.json"))["applied"] == [1]
assert json.load(open("inspect.json"))["migrations"] is True
PY
racket app.rkt > server.log 2>&1 &
pid=$!
ready=0
for i in $(seq 1 200); do
  if curl --max-time 3 -fsS http://127.0.0.1:8080/tasks/1 > task.json 2>/dev/null; then ready=1; break; fi
  if ! kill -0 "$pid" 2>/dev/null; then cat server.log; exit 1; fi
  sleep .1
done
if [[ "$ready" != 1 ]]; then cat server.log >&2; curl -sS -i --max-time 3 http://127.0.0.1:8080/tasks/1 >&2 || true; exit 1; fi
curl -fsS http://127.0.0.1:8080/openapi.json > spec.json
test "$(curl -sS -o missing.json -w '%{http_code}' http://127.0.0.1:8080/tasks/999)" = 404
python3 - <<'PY'
import json
assert json.load(open("task.json")) == {"id":1,"title":"First task"}
assert json.load(open("missing.json")) == {"error":"not-found"}
assert "404" in json.load(open("spec.json"))["paths"]["/tasks/{id}"]["get"]["responses"]
PY
