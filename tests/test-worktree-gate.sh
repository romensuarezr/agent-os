#!/usr/bin/env bash
# tests/test-worktree-gate.sh — Gate plan-en-base + validación --worktree (T-281)
# Casos: (a) no registrado -> aborta; (b) registrado sin plan en base -> aborta;
# (c) dependencia sin ✅ en sprint de la base -> aborta; (d) válido -> procede;
# (e) sprint editado solo en WT no cuenta; (f) fuente única del gate.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
DISPATCH="$ROOT/scripts/agent/opencode-dispatch.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok(){ PASS=$((PASS+1)); echo "  ✅ PASS: $1"; }
ko(){ FAIL=$((FAIL+1)); echo "  ❌ FAIL: $1"; }

# Repo base: main con sprint-54 (T-900 dep T-901 pendiente, T-902 dep T-903 cerrada)
BASE="$TMP/repo"; mkdir -p "$BASE/.agents/tasks" "$BASE/docs/sprints" "$BASE/.agents/context"
cd "$BASE"; git init -q -b main; git config user.email t@t; git config user.name T
mk_task(){ # id deps_line
  printf '# Task-%s\n\n## Dependencias\n\n- **Dependencias**: %s\n' "${1#T-}" "$2" > ".agents/tasks/task-$1.md"
}
mk_task T-900 "T-901"; mk_task T-901 "—"; mk_task T-902 "T-903"; mk_task T-903 "—"
cat > docs/sprints/sprint-54.md <<'EOF'
| T-901 | dep abierta | S | ⬜ Pendiente | — | x |
| T-903 | dep cerrada | S | ✅ Hecho | — | x |
EOF
printf '# Research\n' > docs/sprints/sprint-54-research.md
git add -A; git commit -qm base
BASE_SHA="$(git rev-parse HEAD)"
# Rama "sin plan": sprint sin research en su base para T-904
mk_task T-904 "—"; git add -A; git commit -qm t904
NORESEARCH_SHA="$(git rev-parse HEAD)"
git rm -q docs/sprints/sprint-54-research.md; git commit -qm drop-research
git checkout -q "$BASE_SHA"

WT="$TMP/wt"; git worktree add -q "$WT" -b feat/test-coder "$BASE_SHA" 2>/dev/null
REG="$BASE/.agents/context/dispatched.jsonl"; : > "$REG"
WT_RESOLVED="$(cd "$WT" && pwd -P)"
printf '{"task_id":"T-902","worktree_path":"%s","status":"CREATED"}\n' "$WT_RESOLVED" >> "$REG"

FRESH=$(python3 -c "from datetime import datetime,timedelta,timezone; print((datetime.now(timezone.utc)-timedelta(hours=1)).isoformat())")
cat > "$TMP/inv.yaml" <<EOF
generated_at: "$FRESH"
providers:
  freellmapi:
    models:
      - id: command-a
        probe: {status: tool_ok, date: "$FRESH"}
EOF
echo 'excluded: []' > "$TMP/deny.yaml"
run_dispatch(){ # task base -- dry-run con worktree dado
  local t="$1" b="$2"
  ( cd "$BASE" && WORKTREE_REGISTRY="$REG" PLAN_GATE_BASE="$b" \
    bash "$DISPATCH" --task-id "$t" --model freellmapi/command-a \
    --instruction x --worktree "$WT" --inventory "$TMP/inv.yaml" --denylist "$TMP/deny.yaml" --dry-run --json 2>&1 )
}
echo "== (a) T-900 no registrado -> aborta (sin bypass) =="
OUT="$(run_dispatch T-900 "$BASE_SHA")"; RC=$?
[ $RC -ne 0 ] && ok "exit=$RC" || ko "exit=$RC OUT=$OUT"

echo "== (d) T-902 registrado + dep cerrada + plan en base -> procede =="
OUT="$(run_dispatch T-902 "$BASE_SHA")"; RC=$?
[ $RC -eq 0 ] && echo "$OUT" | grep -q DRY_RUN_OK && ok "exit=0 DRY_RUN_OK" || ko "exit=$RC OUT=$OUT"

echo "== (c) T-900 registrado pero dep T-901 sin ✅ en base -> aborta =="
printf '{"task_id":"T-900","worktree_path":"%s","status":"CREATED"}\n' "$WT_RESOLVED" >> "$REG"
OUT="$(run_dispatch T-900 "$BASE_SHA")"; RC=$?
[ $RC -ne 0 ] && ok "exit=$RC" || ko "exit=$RC OUT=$OUT"

echo "== (e) ✅ solo en working tree NO cuenta (sigue abortando) =="
sed -i 's/⬜ Pendiente/✅ Hecho/' "$BASE/docs/sprints/sprint-54.md"
OUT="$(run_dispatch T-900 "$BASE_SHA")"; RC=$?
grep -q '✅ Hecho' "$BASE/docs/sprints/sprint-54.md" && [ $RC -ne 0 ] && ok "WT editado ignorado, exit=$RC" || ko "exit=$RC"
git -C "$BASE" checkout -q -- docs/sprints/sprint-54.md

echo "== (b) T-904 registrado pero research ausente en base -> aborta =="
printf '{"task_id":"T-904","worktree_path":"%s","status":"CREATED"}\n' "$WT_RESOLVED" >> "$REG"
OUT="$(run_dispatch T-904 "$(git -C "$BASE" rev-parse HEAD)")"; RC=$?
[ $RC -ne 0 ] && ok "exit=$RC" || ko "exit=$RC OUT=$OUT"

echo "== (f) fuente única: gate solo en lib/plan-gate.sh =="
if grep -q 'plan_gate_check' "$ROOT/scripts/agent/worktree-dispatch.sh" \
   && grep -q 'plan_gate_check' "$DISPATCH" \
   && grep -q 'plan_gate_check()' "$ROOT/scripts/agent/lib/plan-gate.sh" \
   && [ "$(grep -rl 'plan_gate_check()' "$ROOT/scripts/agent/" | wc -l | tr -d ' ')" = "1" ]; then
  ok "una sola definición, dos callers"
else ko "fuente del gate no única"; fi

echo "RESULT: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
