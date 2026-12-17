#!/usr/bin/env bash
# tests/test-sprint-step.sh — T-294: fixture por subcomando.
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export AGENT_OS_TEST_MODE=1

# --- Fixture: repo con config fresca, stubs y remoto bare ---
R="$TMP/repo"; mkdir -p "$R/scripts/agent" "$R/.agents/config" "$R/.agents/context" \
  "$R/.agents/tasks" "$R/.agents/skills/orchestrator" "$R/docs/sprints" "$TMP/tests"
cp "$ROOT_DIR/scripts/agent/sprint-step.sh" "$R/scripts/agent/"
NOW=$(date +%Y-%m-%dT%H:%M:%S)
cat > "$R/.agents/config/routing-policy.yaml" <<EOF
benchmarks:
  generated_at: '$NOW'
  task_types:
    code:
      ranking:
      - model: freellmapi/auto
        ok: true
      - model: prov/modelo-uno
        ok: true
      - model: prov/modelo-dos
        ok: true
EOF
cat > "$R/.agents/config/model-inventory.yaml" <<EOF
generated_at: '$NOW'
providers:
  prov:
    models:
    - id: modelo-uno
      probe: {status: tool_ok, date: '$NOW'}
    - id: modelo-dos
      probe: {status: tool_ok, date: '$NOW'}
  otro:
    models:
    - id: modelo-uno
      probe: {status: tool_ok, date: '$NOW'}
EOF
cat > "$R/.agents/config/model-denylist.yaml" <<'EOF'
excluded:
  - id: "prov/modelo-dos"
    reason: "fixture"
EOF
printf '# Task-999\n\n## Caja de archivos\n- scripts/agent/sprint-step.sh\n' > "$R/.agents/tasks/task-999.md"
printf '# AGENTS\n## Normas\n' > "$R/AGENTS.md"
printf '# Orchestrator\n## 15. Transiciones\n' > "$R/.agents/skills/orchestrator/SKILL.md"
printf '| T-999 | x | M | ⬜ Pendiente | — | `.agents/tasks/task-999.md` |\n' > "$R/docs/sprints/sprint-99.md"
printf 'base\n' > "$R/.agents/context/bypass-ledger.jsonl"
printf '.agents/context/deliberation-*.json\n.agents/context/sprint-ledger.jsonl\n.agents/context/sprint-step-logs/\n.agents/context/receipts/\n.agents/context/dispatched.jsonl\n' > "$R/.gitignore"
git init -q -b main "$R"; git -C "$R" config user.email t@t; git -C "$R" config user.name t
git -C "$R" add -A; git -C "$R" commit -qm base
git init -q --bare "$TMP/origin.git"
git -C "$R" remote add origin "$TMP/origin.git"
git -C "$R" push -q origin main

# Stubs
cat > "$TMP/tests/gh" <<EOF
#!/usr/bin/env bash
case "\$1 \$2" in
  "pr view")
    if [ -f "$TMP/ci-pending" ]; then
      echo '{"statusCheckRollup":[{"status":"IN_PROGRESS","conclusion":null}]}'
    else
      echo '{"statusCheckRollup":[{"status":"COMPLETED","conclusion":"SUCCESS"}]}'
    fi ;;
  "pr create")
    while [ \$# -gt 0 ]; do [ "\$1" = "--head" ] && echo "\$2" > "$TMP/pr-head"; shift; done
    echo "https://example.invalid/pull/7" ;;
  "pr merge")
    if [ -f "$TMP/pr-head" ]; then
      git clone -q -b main "$TMP/origin.git" "$TMP/merger" 2>/dev/null || true
      git -C "$TMP/merger" config user.email t@t; git -C "$TMP/merger" config user.name t
      git -C "$TMP/merger" merge -q --no-edit "origin/\$(cat "$TMP/pr-head")" >/dev/null 2>&1 || true
      git -C "$TMP/merger" push -q origin main >/dev/null 2>&1 || true
      rm -f "$TMP/pr-head"
    fi
    echo merged ;;
esac
EOF
cat > "$TMP/tests/verify" <<EOF
#!/usr/bin/env bash
echo x >> "$TMP/verify-calls"; echo '{"status":"PASS"}'
EOF
cat > "$TMP/tests/worktree" <<EOF
#!/usr/bin/env bash
echo x >> "$TMP/worktree-calls"; mkdir -p "$TMP/wt"
printf '{"worktree_path":"%s"}\n' "$TMP/wt"
EOF
cat > "$TMP/tests/dispatch" <<EOF
#!/usr/bin/env bash
echo "\$@" >> "$TMP/dispatch-calls"; echo '{"status":"ok"}'
EOF
cat > "$TMP/tests/merge-cond" <<'EOF'
#!/usr/bin/env bash
echo '{"status":"PASS"}'
EOF
cat > "$TMP/tests/close" <<EOF
#!/usr/bin/env bash
echo "override" >> "$R/.agents/context/bypass-ledger.jsonl"; echo cerrada
EOF
chmod +x "$TMP/tests/"*
export GH_BIN="$TMP/tests/gh" SPRINT_STEP_VERIFY_BIN="$TMP/tests/verify" \
  SPRINT_STEP_WORKTREE_BIN="$TMP/tests/worktree" SPRINT_STEP_DISPATCH_BIN="$TMP/tests/dispatch" \
  SPRINT_STEP_MERGE_COND_BIN="$TMP/tests/merge-cond" SPRINT_STEP_CLOSE_BIN="$TMP/tests/close"
STEP="$R/scripts/agent/sprint-step.sh"
cd "$R"

# T1 model-auto: concreto, fuera de denylist, escalera por proveedor
OUT=$(bash "$STEP" model-auto code); RC=$?
[ "$RC" -eq 0 ] && echo "$OUT" | grep -q '"model": "prov/modelo-uno"' \
  && echo "$OUT" | grep -q 'otro/modelo-uno' && ! echo "$OUT" | grep -q 'modelo-dos' \
  && ok "T1 model-auto escalera sin router ni denylist" || ko "T1 $OUT"

# T2 benchmark caducado => parada a humano
sed -i "s/generated_at: '.*'/generated_at: '2020-01-01T00:00:00'/" .agents/config/routing-policy.yaml
bash "$STEP" model-auto code >/dev/null 2>&1; [ $? -ne 0 ] \
  && ok "T2 benchmark caducado aborta" || ko "T2"
sed -i "s/generated_at: '.*'/generated_at: '$NOW'/" .agents/config/routing-policy.yaml
git checkout -q -- .agents/config/routing-policy.yaml 2>/dev/null || true
# restaurar fecha fresca tras checkout (el fixture nació fresco)
sed -i "s/generated_at: '.*'/generated_at: '$NOW'/" .agents/config/routing-policy.yaml
git add -A; git commit -qm "fixture fresco" ; git push -q origin main

# T3 dispatch: crea worktree, modelo concreto, instrucción llega al worker
OUT=$(bash "$STEP" dispatch T-999 --instruction "haz la tarea"); RC=$?
[ "$RC" -eq 0 ] && grep -q "prov/modelo-uno" "$TMP/dispatch-calls" \
  && grep -q "haz la tarea" "$TMP/dispatch-calls" \
  && ok "T3 dispatch real con modelo concreto" || ko "T3 $OUT"

# T4 dispatch idempotente: worktree registrado se reutiliza
mkdir -p "$TMP/wt2"
printf '{"task_id":"T-998","branch":"main","worktree_path":"%s"}\n' "$TMP/wt2" > .agents/context/dispatched.jsonl
BEFORE=$(wc -l < "$TMP/worktree-calls")
bash "$STEP" dispatch T-998 --instruction "otra" >/dev/null 2>&1; RC=$?
AFTER=$(wc -l < "$TMP/worktree-calls")
[ "$RC" -eq 0 ] && [ "$BEFORE" = "$AFTER" ] && ok "T4 despacho idempotente" || ko "T4 rc=$RC"
rm -f .agents/context/dispatched.jsonl

# T5 guardia de rol: código sucio del coordinador aborta
echo cambio >> scripts/agent/sprint-step.sh
bash "$STEP" dispatch T-999 --instruction "x" >/dev/null 2>&1; [ $? -ne 0 ] \
  && ok "T5 guardia de rol caza implementación del coordinador" || ko "T5"
git checkout -q -- scripts/agent/sprint-step.sh

# T6 evaluate + recibo por SHA (segunda vez no repite juez)
bash "$STEP" evaluate T-999 >/dev/null 2>&1; RC1=$?
bash "$STEP" evaluate T-999 >/dev/null 2>&1; RC2=$?
CALLS=$(wc -l < "$TMP/verify-calls")
[ "$RC1" -eq 0 ] && [ "$RC2" -eq 0 ] && [ "$CALLS" -eq 1 ] \
  && ok "T6 evaluate con recibo por SHA" || ko "T6 rc=$RC1/$RC2 calls=$CALLS"

# T7 evaluate --wait-ci pendiente != FAIL (exit 2)
touch "$TMP/ci-pending"
SPRINT_STEP_CI_TIMEOUT=0 bash "$STEP" evaluate T-999 --pr 7 --wait-ci >/dev/null 2>&1; RC=$?
rm -f "$TMP/ci-pending"
[ "$RC" -eq 2 ] && ok "T7 CI pendiente es exit 2" || ko "T7 rc=$RC"

# T8 deliberación inmutable
echo '{"verdict":"SIN_REVISOR"}' > .agents/context/deliberation-T-999.json
bash "$STEP" evaluate T-999 >/dev/null 2>&1
echo '{"verdict":"CONSENSO"}' > .agents/context/deliberation-T-999.json
bash "$STEP" evaluate T-999 >/dev/null 2>&1; [ $? -ne 0 ] \
  && ok "T8 deliberación reescrita aborta" || ko "T8"
rm -f .agents/context/deliberation-T-999.json

# T9 close real: cierra y commitea el ledger que quedó fuera
OUT=$(bash "$STEP" close T-999 --override-reason "operador"); RC=$?
[ "$RC" -eq 0 ] && [ -z "$(git status --porcelain)" ] \
  && ok "T9 close con ledger commiteado" || ko "T9 $OUT $(git status --porcelain)"

# T10 merge-close: CI + merge-conditional + merge + cierre
OUT=$(bash "$STEP" merge-close T-999 --pr 7 --override-reason "operador"); RC=$?
[ "$RC" -eq 0 ] && ok "T10 merge-close completo" || ko "T10 $OUT"

# T11 amplify-box: caja en base vía PR y rebase
git checkout -qb feat/T-999
echo trabajo > trabajo.txt; git add trabajo.txt; git commit -qm trabajo
OUT=$(bash "$STEP" amplify-box T-999 tests/nuevo.sh); RC=$?
[ "$RC" -eq 0 ] && grep -q "tests/nuevo.sh" .agents/tasks/task-999.md \
  && ok "T11 amplify-box en base con rebase" || ko "T11 $OUT"

# T12 digest y report generados desde registros
bash "$STEP" digest | grep -q '"step": "digest"' && ok "T12 digest" || ko "T12"
bash "$STEP" report | grep -q '"transitions"' && ok "T12b report desde ledger" || ko "T12b"

# T13 anotaciones de producción: dos scores bajos demueven en model-auto
bash "$STEP" annotate-model --model prov/modelo-uno --role coordinator --task T-999 --type code --score 1 --outcome fallo --note "no entregó diff" >/dev/null 2>&1; RC1=$?
bash "$STEP" annotate-model --model prov/modelo-uno --role qa-judge --task T-998 --type code --score 2 --outcome parcial --note "entrega incompleta" >/dev/null 2>&1; RC2=$?
OUT=$(bash "$STEP" model-auto code)
[ "$RC1" -eq 0 ] && [ "$RC2" -eq 0 ] && echo "$OUT" | grep -q '"model": "otro/modelo-uno"' \
  && ok "T13 producción demueve modelo con media baja" || ko "T13 $OUT"

# T14 production-report compara benchmark vs trabajo real
OUT=$(bash "$STEP" production-report)
echo "$OUT" | grep -q '"benchmark_rank": 2' && echo "$OUT" | grep -q '"production_avg": 1.5' \
  && ok "T14 production-report benchmark vs producción" || ko "T14 $OUT"

OUT=$(bash "$ROOT_DIR/scripts/agent/sprint-step.sh" sprint-report sprint-55 2>/dev/null)
echo "$OUT" | grep -q "Acta de sprint" && ok "sprint-report genera acta" || ko "sprint-report"
echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
