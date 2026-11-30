#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
export LOOM_PRIVATE_TASKS_DB="$tmp/tasks.db"
export LOOM_PRIVATE_TASKS_PORT=18884 LOOM_DEMO_PASSWORD=local-test-password-only
racket examples/private-tasks/app.rkt >"$tmp/server.log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; cat "$tmp/server.log"; rm -rf "$tmp"' EXIT
base=http://127.0.0.1:18884
request() { curl -sS --max-time 10 -o "$tmp/result" -w '%{http_code}' "$@"; }
token() { python3 -c 'import json,sys; print(json.load(sys.stdin)["csrf"])' <"$tmp/result"; }
ready=0
for i in $(seq 1 40); do
  if curl -fsS --max-time 2 "$base/openapi.json" >/dev/null; then ready=1; break; fi
  sleep 1
done
test "$ready" = 1
test "$(request "$base/tasks/1")" = 401
test "$(request -c "$tmp/a" "$base/session")" = 200
a=$(token)
cp "$tmp/a" "$tmp/guest"
test "$(request -b "$tmp/a" -c "$tmp/a" -H 'Content-Type: application/json' -H "X-Loom-CSRF: $a" -d '{"username":"alice","password":"local-test-password-only"}' "$base/login")" = 200
alice=$(token)
test "$a" != "$alice"
test "$(request -b "$tmp/guest" "$base/tasks/1")" = 401
test "$(request -c "$tmp/b" "$base/session")" = 200
b=$(token)
test "$(request -b "$tmp/b" -c "$tmp/b" -H 'Content-Type: application/json' -H "X-Loom-CSRF: $b" -d '{"username":"bob","password":"local-test-password-only"}' "$base/login")" = 200
bob=$(token)
test "$(request -b "$tmp/a" "$base/tasks/1")" = 200
test "$(request -b "$tmp/a" "$base/tasks/2")" = 404
test "$(request -b "$tmp/b" "$base/tasks/1")" = 404
test "$(request -b "$tmp/b" "$base/tasks/2")" = 200
patch() { request -b "$tmp/$1" -X PATCH -H 'Content-Type: application/json' "${@:2}"; }
test "$(patch a -d '{"title":"wrong"}' "$base/tasks/1")" = 403
test "$(patch a -H "X-Loom-CSRF: $bob" -d '{"title":"wrong"}' "$base/tasks/1")" = 403
test "$(patch a -H "X-Loom-CSRF: $alice" -H "X-Loom-CSRF: $alice" -d '{"title":"wrong"}' "$base/tasks/1")" = 403
test "$(patch a -H "X-Loom-CSRF: $alice" -d '{"title":"wrong"}' "$base/tasks/2")" = 404
test "$(patch a -H "X-Loom-CSRF: $alice" -d '{"title":"wrong","owner":"bob"}' "$base/tasks/1")" = 400
test "$(patch a -H "X-Loom-CSRF: $alice" -d '{"title":"updated"}' "$base/tasks/1")" = 200
test "$(request -b "$tmp/a" "$base/tasks/1")" = 200
python3 -c 'import json,sys; assert json.load(sys.stdin)=={"id":1,"owner":"alice","title":"updated"}' <"$tmp/result"
test "$(request -b "$tmp/b" "$base/tasks/2")" = 200
python3 -c 'import json,sys; assert json.load(sys.stdin)["title"]=="Bob task"' <"$tmp/result"
cp "$tmp/a" "$tmp/old"
test "$(request -b "$tmp/a" -c "$tmp/a" -X POST -H "X-Loom-CSRF: $alice" "$base/logout")" = 200
test "$(request -b "$tmp/old" "$base/tasks/1")" = 401
python3 - "$tmp/tasks.db" <<'PY'
import sqlite3,sys
with sqlite3.connect(sys.argv[1]) as c:
    assert c.execute("SELECT id, owner, title FROM tasks ORDER BY id").fetchall()==[(1,"alice","updated"),(2,"bob","Bob task")]
PY
echo "Private tasks HTTP acceptance passed"
