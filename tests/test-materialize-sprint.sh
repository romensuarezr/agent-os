#!/usr/bin/env bash
# tests/test-materialize-sprint.sh — T-295
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"; mkdir -p "$R/docs/sprints" "$R/.agents/tasks" "$R/docs/idea-inbox"
echo "# Roadmap" > "$R/roadmap.md"
echo "# Idea fixture" > "$R/docs/idea-inbox/2026-01-01-fixture.md"

cat > "$TMP/propuesta.json" <<'EOF'
{"sprint":{"number":99,"title":"Fixture","regime":"Régimen Desatendido A"},
 "research":"Evidencia del fixture.",
 "tasks":[
  {"id":"T-901","title":"Primera","size":"S","deps":[],"box":["scripts/a.sh (NUEVO)","tests/test-a.sh (NUEVO)"],
   "criteria":[{"text":"funciona","test":"bash tests/test-a.sh"}]},
  {"id":"T-902","title":"Segunda","size":"M","deps":["T-901"],"box":["scripts/a.sh (NUEVO)","tests/test-b.sh (NUEVO)"],
   "criteria":[{"text":"funciona","test":"bash tests/test-b.sh"}]},
  {"id":"T-903","title":"Paralela","size":"S","deps":[],"box":["scripts/a.sh (NUEVO)","tests/test-c.sh (NUEVO)"],
   "criteria":[{"text":"funciona","test":"bash tests/test-c.sh"}]}]}
EOF

# T1 materializa sprint+research+tasks+roadmap
OUT=$(bash "$ROOT_DIR/scripts/agent/materialize-sprint.sh" "$TMP/propuesta.json" --root "$R"); RC=$?
[ "$RC" -eq 0 ] && [ -f "$R/docs/sprints/sprint-99.md" ] \
  && [ -f "$R/docs/sprints/sprint-99-research.md" ] \
  && [ -f "$R/.agents/tasks/task-901.md" ] && grep -q "Sprint 99" "$R/roadmap.md" \
  && grep -q "test: \`bash tests/test-a.sh\`" "$R/.agents/tasks/task-901.md" \
  && ok "T1 materializa completo" || ko "T1 $OUT"

# T2 sin research aborta sin escribir
python3 -c "import json; p=json.load(open('$TMP/propuesta.json')); p['sprint']['number']=98; del p['research']; json.dump(p, open('$TMP/sin-research.json','w'))"
bash "$ROOT_DIR/scripts/agent/materialize-sprint.sh" "$TMP/sin-research.json" --root "$R" >/dev/null 2>&1; RC=$?
[ "$RC" -ne 0 ] && [ ! -f "$R/docs/sprints/sprint-98.md" ] \
  && ok "T2 sin research aborta sin estado parcial" || ko "T2 rc=$RC"

# T3 criterio sin test aborta
python3 -c "import json; p=json.load(open('$TMP/propuesta.json')); p['sprint']['number']=97; p['tasks'][0]['criteria']=[{'text':'sin test'}]; json.dump(p, open('$TMP/sin-test.json','w'))"
bash "$ROOT_DIR/scripts/agent/materialize-sprint.sh" "$TMP/sin-test.json" --root "$R" >/dev/null 2>&1; RC=$?
[ "$RC" -ne 0 ] && [ ! -f "$R/docs/sprints/sprint-97.md" ] \
  && ok "T3 criterio sin test aborta" || ko "T3 rc=$RC"

# T4 derive-lanes: niveles y conflicto de caja compartida
OUT=$(cd "$R" && python3 "$ROOT_DIR/scripts/agent/derive-lanes.py" docs/sprints/sprint-99.md --root "$R")
echo "$OUT" | grep -q '"level": 0' && echo "$OUT" | grep -q 'T-902' \
  && echo "$OUT" | grep -q '"conflicts": \[{"tasks": \["T-901", "T-903"\]' \
  && ok "T4 derive-lanes con conflicto de caja" || ko "T4 $OUT"

# T5 check-inbox --json
OUT=$(cd "$R" && bash "$ROOT_DIR/scripts/agent/check-inbox.sh" --json)
echo "$OUT" | grep -q '"title": "Idea fixture"' && ok "T5 check-inbox --json" || ko "T5 $OUT"

# T6 check-sprint --next --json con extracto
git init -q -b main "$R" 2>/dev/null || true
OUT=$(cd "$R" && bash "$ROOT_DIR/scripts/agent/check-sprint.sh" --next --json)
echo "$OUT" | grep -q '"next": "T-901"' && echo "$OUT" | grep -q 'Caja de archivos' \
  && ok "T6 check-sprint --next con extracto" || ko "T6 $OUT"

# T7 título con | aborta (no rompe la tabla del registro)
python3 -c "import json; p=json.load(open('$TMP/propuesta.json')); p['sprint']['number']=96; p['tasks'][0]['title']='a|b'; json.dump(p, open('$TMP/malo.json','w'))"
bash "$ROOT_DIR/scripts/agent/materialize-sprint.sh" "$TMP/malo.json" --root "$R" >/dev/null 2>&1; RC=$?
[ "$RC" -ne 0 ] && [ ! -f "$R/docs/sprints/sprint-96.md" ] && ok "T7 título con | aborta" || ko "T7"

# T8 ventanas de decisión desde la propuesta + telemetría en ledger
python3 -c "import json; p=json.load(open('$TMP/propuesta.json')); p['sprint']['number']=95; p['tasks']=[dict(p['tasks'][0], id='T-904')]; p['decisions']=[{'decision':'régimen','options':'A/B','recommendation':'A','decided':'A'}]; json.dump(p, open('$TMP/decisiones.json','w'))"
bash "$ROOT_DIR/scripts/agent/materialize-sprint.sh" "$TMP/decisiones.json" --root "$R" >/dev/null 2>&1; RC=$?
[ "$RC" -eq 0 ] && grep -q "| régimen | A/B | A | A |" "$R/docs/sprints/sprint-95.md" \
  && grep -q '"step": "materialize-sprint"' "$R/.git/agent-os/sprint-ledger.jsonl" \
  && ok "T8 ventanas desde propuesta y telemetría" || ko "T8 rc=$RC"

# T9 plan-draft, rendición y transición sprint+roadmap
OUT=$(cd "$R" && bash "$ROOT_DIR/scripts/agent/check-sprint.sh" --plan-draft T-901 --json)
echo "$OUT" | grep -q '"step": "plan-draft"' && ok "T9 plan-draft desde task file" || ko "T9 $OUT"
mkdir -p "$R/.agents/context"; printf '{"task_id":"T-901","branch":"feat/T-901","status":"CREATED"}\n' > "$R/.agents/context/dispatched.jsonl"
OUT=$(cd "$R" && bash "$ROOT_DIR/scripts/agent/check-sprint.sh" --rendicion --json)
echo "$OUT" | grep -q '"total": 1' && ok "T9b tabla de rendición" || ko "T9b $OUT"
OUT=$(cd "$R" && bash "$ROOT_DIR/scripts/agent/check-sprint.sh" --transition T-901 --to done --json)
echo "$OUT" | grep -q '"to": "done"' && grep -q "✅ Hecho" "$R/docs/sprints/sprint-99.md" \
  && ! grep -q "T-901: done" "$R/roadmap.md" && ok "T9c estado solo en sprint file" || ko "T9c $OUT"

# T10 scout skeleton sin red
bash "$ROOT_DIR/scripts/agent/scout.sh" --skeleton "tema" | grep -q "## Huecos sin comprobar" \
  && ok "T10 esqueleto de research por scout" || ko "T10"

echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
