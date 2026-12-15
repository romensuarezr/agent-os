#!/usr/bin/env bash
# tests/test-deliberate-plan.sh — Revisor y cierre no autoaprobables (T-287)
# Rojo→verde por guarda: cada elusión (mock/override sin test-mode, SIN_REVISOR,
# staging fuera de caja, FORCE sin justificación) debe fallar nombrando T-287;
# con test-mode registrado o juez PASS, el flujo legítimo pasa.
# Determinista: sin red ni modelos reales (fake-agy local y juez stub en fixture).
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
DP="$ROOT/scripts/agent/deliberate-plan.sh"
CT_FIXTURE_SRC="$ROOT/scripts/agent/close-task.sh"
CS="$ROOT/scripts/agent/close-sprint.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok(){ PASS=$((PASS+1)); echo "  ✅ PASS: $1"; }
ko(){ FAIL=$((FAIL+1)); echo "  ❌ FAIL: $1"; }
cd "$ROOT"

# Plan mínimo sin cláusula de skills: no dispara validación de skills declaradas.
PLAN="$TMP/plan.md"
printf '# Plan fixture T-287\n\nObjetivo de prueba determinista.\n' > "$PLAN"
MOCK_JSON='{"verdict":"CONSENSO","objections":[],"corrections":[],"skills_evaluation":{"status":"ok"},"design_summary":"fixture ok"}'

echo "== 1. deliberate-plan.sh --mock sin AGENT_OS_TEST_MODE -> exit != 0 (T-287) =="
OUT1="$(env -u AGENT_OS_TEST_MODE -u AGY_CERT_MODE -u ORCA_CERT_MODE -u AGY_BIN_OVERRIDE -u ORCA_BIN_OVERRIDE \
  bash "$DP" --plan "$PLAN" --output "$TMP/out1.json" --mock "$MOCK_JSON" --json 2>&1)"; RC1=$?
if [ "$RC1" -ne 0 ] && printf '%s' "$OUT1" | grep -q "T-287" && printf '%s' "$OUT1" | grep -q "AGENT_OS_TEST_MODE" && [ ! -f "$TMP/out1.json" ]; then
  ok "--mock sin test-mode rechazado (rc=$RC1, sin veredicto emitido)"
else
  ko "rc=$RC1 OUT=$OUT1"
fi

echo "== 2. deliberate-plan.sh --mock con AGENT_OS_TEST_MODE=1 -> honrado (CONSENSO) =="
# Sin --task-id (T-UNKNOWN): el script no persiste deliberation-T-*.json en el repo real.
OUT2="$(AGENT_OS_TEST_MODE=1 bash "$DP" --plan "$PLAN" --output "$TMP/out2.json" --mock "$MOCK_JSON" --json 2>&1)"; RC2=$?
if [ "$RC2" -eq 0 ] && python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["verdict"]=="CONSENSO" and d["evaluator_tier"]=="mock"' "$TMP/out2.json" 2>/dev/null; then
  ok "--mock con test-mode honrado (verdict CONSENSO, tier mock)"
else
  ko "rc=$RC2 OUT=$OUT2"
fi

echo "== 3a. AGY_BIN_OVERRIDE sin test-mode -> fallo inmediato T-287 (comportamiento implementado) =="
OUT3="$(env -u AGENT_OS_TEST_MODE -u AGY_CERT_MODE -u ORCA_CERT_MODE \
  AGY_BIN_OVERRIDE=/bin/true bash "$DP" --plan "$PLAN" --output "$TMP/out3.json" --json 2>&1)"; RC3=$?
if [ "$RC3" -ne 0 ] && printf '%s' "$OUT3" | grep -q "T-287" && printf '%s' "$OUT3" | grep -q "AGY_BIN_OVERRIDE"; then
  ok "override sin test-mode rechazado (rc=$RC3)"
else
  ko "rc=$RC3 OUT=$OUT3"
fi

echo "== 3b. AGY_BIN_OVERRIDE con test-mode -> binario ejecutado (fake-agy local) =="
cat > "$TMP/fake-agy" <<EOF
#!/usr/bin/env bash
if [ "\${1:-}" = "--help" ]; then exit 0; fi
echo invocado >> "$TMP/agy.log"
cat <<'JSON'
<!-- VERDICT_JSON_START -->
{"verdict":"CONSENSO","objections":[],"corrections":[],"skills_evaluation":{"status":"ok"},"design_summary":"fake-agy fixture T-287"}
<!-- VERDICT_JSON_END -->
JSON
EOF
chmod +x "$TMP/fake-agy"
OUT3B="$(AGENT_OS_TEST_MODE=1 AGY_BIN_OVERRIDE="$TMP/fake-agy" AGY_ALLOW_DIRTY=1 \
  bash "$DP" --plan "$PLAN" --output "$TMP/out3b.json" --no-orca --json 2>&1)"; RC3B=$?
if [ "$RC3B" -eq 0 ] && [ -f "$TMP/agy.log" ] && python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["verdict"]=="CONSENSO" and d["evaluator_tier"]=="agy" and "fake-agy fixture" in d["design_summary"]' "$TMP/out3b.json" 2>/dev/null; then
  ok "override con test-mode honrado (fake-agy invocado, tier agy)"
else
  ko "rc=$RC3B OUT=$OUT3B log=$(cat "$TMP/agy.log" 2>/dev/null)"
fi

# --- Fixture repo para close-task.sh: core copiado + juez/digest/higiene stub ---
# El stub de deliberate-plan.sh emite el veredicto horneado en $2; el resto de
# stubs aíslan el comportamiento bajo prueba (staging/juez) de digest e higiene.
make_close_fixture(){
  local R="$1" N="$2" VERDICT="$3"
  mkdir -p "$R/.agents/tasks" "$R/.agents/context" "$R/docs/sprints" "$R/scripts"
  cp -R "$ROOT/scripts/agent" "$R/scripts/agent"
  cat > "$R/scripts/agent/deliberate-plan.sh" <<EOF
#!/usr/bin/env bash
echo '{"verdict":"$VERDICT","objections":[],"corrections":[],"skills_evaluation":{"status":"ok"},"design_summary":"stub judge"}'
EOF
  printf '#!/usr/bin/env bash\nexit 0\n' > "$R/scripts/agent/design-digest.sh"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$R/scripts/agent/inventory-check.sh"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$R/scripts/agent/lib/locator-hygiene.sh"
  chmod +x "$R/scripts/agent/deliberate-plan.sh" "$R/scripts/agent/design-digest.sh" \
           "$R/scripts/agent/inventory-check.sh" "$R/scripts/agent/lib/locator-hygiene.sh"
  cat > "$R/.agents/tasks/task-$N.md" <<EOF
# Task-$N fixture
## Caja de archivos
- \`inside.txt\`
- \`.agents/tasks/task-$N.md\`
## Estado de aprobación y deliberación
- **Estado**: PENDIENTE
- [ ] Sesión cerrada correctamente
EOF
  printf '| T-%s | x | S | ⬜ Pendiente | — |\n' "$N" > "$R/docs/sprints/sprint-99.md"
  printf 'base\n' > "$R/inside.txt"
  git -C "$R" init -q -b main && git -C "$R" config user.email t@t && git -C "$R" config user.name T
  git -C "$R" add -A && git -C "$R" commit -qm base
  git -C "$R" rev-parse HEAD
}

echo "== 4. close-task.sh con deliberación SIN_REVISOR (desatendido) -> bloquea sin marcar ni archivar =="
R4="$TMP/r4"; BASE4="$(make_close_fixture "$R4" 901 CONSENSO)"
printf '{"verdict":"SIN_REVISOR"}\n' > "$R4/.agents/context/deliberation-T-901.json"
OUT4="$(cd "$R4" && AGENT_OS_UNATTENDED=1 SKIP_SPRINT_CHECK=1 bash scripts/agent/close-task.sh T-901 "test(T-901): cierre" 2>&1)"; RC4=$?
if [ "$RC4" -ne 0 ] && printf '%s' "$OUT4" | grep -q "SIN_REVISOR" \
   && [ -f "$R4/.agents/tasks/task-901.md" ] && [ ! -e "$R4/.agents/tasks/_archived/task-901.md" ] \
   && grep -q "PENDIENTE" "$R4/.agents/tasks/task-901.md" \
   && grep -q -- "- \[ \] Sesión cerrada" "$R4/.agents/tasks/task-901.md" \
   && grep -q "⬜ Pendiente" "$R4/docs/sprints/sprint-99.md" \
   && [ "$(git -C "$R4" rev-parse HEAD)" = "$BASE4" ]; then
  ok "SIN_REVISOR bloquea: exit!=0, task sin marcar, sin archivar, HEAD intacto"
else
  ko "rc=$RC4 OUT=$OUT4"
fi

echo "== 4b. close-task.sh sin deliberación y juez SIN_REVISOR (desatendido) -> bloquea antes de marcar =="
R4B="$TMP/r4b"; BASE4B="$(make_close_fixture "$R4B" 903 SIN_REVISOR)"
OUT4B="$(cd "$R4B" && AGENT_OS_UNATTENDED=1 SKIP_SPRINT_CHECK=1 bash scripts/agent/close-task.sh T-903 "test(T-903): cierre" 2>&1)"; RC4B=$?
if [ "$RC4B" -ne 0 ] && printf '%s' "$OUT4B" | grep -q "SIN_REVISOR" \
   && [ -f "$R4B/.agents/tasks/task-903.md" ] && [ ! -e "$R4B/.agents/tasks/_archived/task-903.md" ] \
   && grep -q "PENDIENTE" "$R4B/.agents/tasks/task-903.md" \
   && [ "$(git -C "$R4B" rev-parse HEAD)" = "$BASE4B" ]; then
  ok "juez SIN_REVISOR sin deliberación previa bloquea antes de marcar ✅"
else
  ko "rc=$RC4B OUT=$OUT4B"
fi

echo "== 5. close-task.sh limita git add a la caja (fuera de caja no entra al commit) =="
R5="$TMP/r5"; make_close_fixture "$R5" 902 CONSENSO >/dev/null
printf 'cambio en caja\n' >> "$R5/inside.txt"
printf 'fuera de caja\n' > "$R5/fuera.txt"
printf 'nota de cierre\n' >> "$R5/.agents/tasks/task-902.md"
OUT5="$(cd "$R5" && AGENT_OS_UNATTENDED=1 SKIP_SPRINT_CHECK=1 bash scripts/agent/close-task.sh T-902 "test(T-902): cierre" 2>&1)"; RC5=$?
HEAD_FILES="$(git -C "$R5" show --name-only --pretty=format: HEAD 2>/dev/null)"
if [ "$RC5" -eq 0 ] && [ -f "$R5/.agents/tasks/_archived/task-902.md" ] \
   && printf '%s\n' "$HEAD_FILES" | grep -qx "inside.txt" \
   && printf '%s\n' "$HEAD_FILES" | grep -qx ".agents/tasks/_archived/task-902.md" \
   && ! printf '%s\n' "$HEAD_FILES" | grep -qx "fuera.txt" \
   && [ -f "$R5/fuera.txt" ] && git -C "$R5" status --porcelain | grep -q "?? fuera.txt"; then
  ok "staging acotado a la caja: dentro sí, fuera.txt queda untracked fuera del commit"
else
  ko "rc=$RC5 OUT=$OUT5 HEAD_FILES=$HEAD_FILES"
fi

echo "== 6. close-sprint.sh FORCE=1 sin justificación -> exit != 0 (ausente, vacía y solo espacios) =="
R6="$TMP/r6"; mkdir -p "$R6/docs/sprints"
cat > "$R6/docs/sprints/sprint-98.md" <<'EOF'
# Sprint 98 fixture
## Estado
🟡 En curso
## Tareas
| T-901 | x | S | ✅ Completada |
| T-902 | x | S | ⬜ Pendiente |
EOF
git -C "$R6" init -q -b main && git -C "$R6" config user.email t@t && git -C "$R6" config user.name T
git -C "$R6" add -A && git -C "$R6" commit -qm base
cs_blocked(){ [ -f "$R6/docs/sprints/sprint-98.md" ] && [ ! -e "$R6/docs/sprints/_archived/sprint-98.md" ] && [ -z "$(git -C "$R6" status --porcelain)" ]; }
OUT6="$(cd "$R6" && env -u FORCE_REASON FORCE=1 bash "$CS" sprint-98 2>&1)"; RC6=$?
if [ "$RC6" -ne 0 ] && printf '%s' "$OUT6" | grep -q "T-287" && cs_blocked; then
  ok "FORCE=1 sin --force-reason rechazado, sprint intacto"
else
  ko "rc=$RC6 OUT=$OUT6"
fi
OUT6B="$(cd "$R6" && env -u FORCE_REASON FORCE=1 bash "$CS" sprint-98 --force-reason= 2>&1)"; RC6B=$?
if [ "$RC6B" -ne 0 ] && printf '%s' "$OUT6B" | grep -q "T-287" && cs_blocked; then
  ok "FORCE=1 con --force-reason= vacío rechazado"
else
  ko "rc=$RC6B OUT=$OUT6B"
fi
OUT6C="$(cd "$R6" && FORCE=1 FORCE_REASON="   " bash "$CS" sprint-98 2>&1)"; RC6C=$?
if [ "$RC6C" -ne 0 ] && cs_blocked; then
  ok "FORCE=1 con justificación de solo espacios rechazado"
else
  ko "rc=$RC6C OUT=$OUT6C"
fi

echo "RESULT: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
