#!/usr/bin/env bash
# ==============================================================================
# tests/test-close-task-override.sh — Suite para --override-reason en close-task.sh (T-289)
# ==============================================================================
# Cubre:
#   - SIN_REVISOR bloquea sin --override-reason
#   - SIN_REVISOR permite con --override-reason "motivo" + registra en bypass-ledger.jsonl
# ==============================================================================

set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
CLOSE_TASK="$ROOT/scripts/agent/close-task.sh"
DELIBERATE="$ROOT/scripts/agent/deliberate-plan.sh"
PASS_COUNT=0
FAIL_COUNT=0

note() { echo "  [NOTE] $*"; }
fail() { echo "  [FAIL] $*"; FAIL_COUNT=$((FAIL_COUNT + 1)); }
pass() { echo "  [PASS] $*"; PASS_COUNT=$((PASS_COUNT + 1)); }

mk_repo() {
  local r
  r=$(mktemp -d)
  git -C "$r" init -q -b main
  git -C "$r" config user.email t@t.t; git -C "$r" config user.name t
  mkdir -p "$r/docs/sprints" "$r/.agents/tasks" "$r/.agents/context" "$r/scripts/agent" "$r/scripts/agent/lib"
  # Copiar scripts necesarios
  cp "$CLOSE_TASK" "$r/scripts/agent/close-task.sh"; chmod +x "$r/scripts/agent/close-task.sh"
  cp "$DELIBERATE" "$r/scripts/agent/deliberate-plan.sh"; chmod +x "$r/scripts/agent/deliberate-plan.sh"
  cp "$ROOT/scripts/agent/lib/log-bypass.sh" "$r/scripts/agent/lib/log-bypass.sh"
  cp "$ROOT/scripts/agent/lib/verify-commit.sh" "$r/scripts/agent/lib/verify-commit.sh"
  cp "$ROOT/scripts/agent/lib/locator-hygiene.sh" "$r/scripts/agent/lib/locator-hygiene.sh"
  cp "$ROOT/scripts/agent/lib/cli-help.sh" "$r/scripts/agent/lib/cli-help.sh"
  cp "$ROOT/scripts/agent/design-digest.sh" "$r/scripts/agent/design-digest.sh"; chmod +x "$r/scripts/agent/design-digest.sh"
  # AÑADIDO: cd al repo temporal para que git rev-parse resuelva aquí (no en el repo principal)
  cd "$r"
}

# Resto de las suites (T1–T7) usando cd "$r" como raíz

# ------------------------------------------------------------------------------
# T8: deliberation SIN_REVISOR previa + --override-reason no bloquea en la
# guardia previa; sin motivo sigue bloqueando (regresión cierre T-289).
# ------------------------------------------------------------------------------
echo "=== T8: guardia previa SIN_REVISOR respeta override declarado ==="
R=$(mktemp -d)
git -C "$R" init -q -b main
git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
mkdir -p "$R/docs/sprints" "$R/.agents/tasks" "$R/.agents/context" "$R/scripts/agent/lib"
cp "$CLOSE_TASK" "$R/scripts/agent/close-task.sh"
cp "$ROOT/scripts/agent/lib/cli-help.sh" "$R/scripts/agent/lib/cli-help.sh"
cat > "$R/docs/sprints/sprint-55.md" <<'SPRINT'
# Sprint 55 — Régimen Desatendido
| T-289 | Override | T | 2 | .agents/tasks/task-289.md |
SPRINT
printf '# Task-289\n## Caja de archivos\n- `scripts/agent/close-task.sh`\n' > "$R/.agents/tasks/task-289.md"
printf '{"verdict":"SIN_REVISOR"}\n' > "$R/.agents/context/deliberation-T-289.json"
git -C "$R" add -A; git -C "$R" commit -qm base
OUT=$(cd "$R" && bash scripts/agent/close-task.sh T-289 2>&1); RC=$?
if [ $RC -ne 0 ] && echo "$OUT" | grep -q "CIERRE BLOQUEADO"; then
  pass "T8a sin motivo la guardia previa bloquea"
else
  fail "T8a debería bloquear sin motivo (rc=$RC)"
fi
OUT=$(cd "$R" && bash scripts/agent/close-task.sh T-289 --override-reason "operador autoriza" 2>&1); RC=$?
if echo "$OUT" | grep -q "override declarado"; then
  pass "T8b con motivo la guardia previa deja pasar al override"
else
  fail "T8b debería dejar pasar con motivo: $OUT"
fi
rm -rf "$R"

# ------------------------------------------------------------------------------
# T9: caja ya mergeada y task file sin modificar: el único cambio es la
# marca ✅ del sprint; el check de stage no debe abortar (cierre T-289).
# ------------------------------------------------------------------------------
echo "=== T9: stage del sprint antes del check Nada en stage ==="
if grep -A8 "Verificar que hay algo que commitear" "$CLOSE_TASK" | grep -q "SPRINT_ACTIVE"; then
  pass "T9 el sprint file se stagea antes del check de stage"
else
  fail "T9 el sprint file no se stagea antes del check"
fi

echo "======================================================"
echo "  PASS = $PASS_COUNT  FAIL = $FAIL_COUNT"
[ "$FAIL_COUNT" -eq 0 ]
