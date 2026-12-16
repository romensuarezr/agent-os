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
  cp "$ROOT/scripts/agent/inventory-check.sh" "$r/scripts/agent/inventory-check.sh"; chmod +x "$r/scripts/agent/inventory-check.sh"
  # Sprint con régimen desatendido
  cat > "$r/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
  printf '# Research\n' > "$r/docs/sprints/sprint-55-research.md"
  # Task file con caja
  cat > "$r/.agents/tasks/task-289.md" <<'EOF'
# Task-289
## Caja de archivos
- `allowed.txt`
EOF
  # roadmap
  cat > "$r/roadmap.md" <<'EOF'
# Roadmap
## Sprint 55
- T-289 Bypass ledger
EOF
  git -C "$r" add -A
  git -C "$r" commit -qm "base"
  # Rama de feature
  git -C "$r" checkout -q -b feat/T-289-coder
  printf '%s' "$r"
}

cleanup_repo() {
  rm -rf "$1"
}

# ------------------------------------------------------------------------------
# T1: SIN_REVISOR en deliberation bloquea cierre SIN --override-reason
# ------------------------------------------------------------------------------
echo "=== T1: SIN_REVISOR bloquea sin --override-reason ==="
R=$(mk_repo)
# Crear deliberation con SIN_REVISOR
cat > "$R/.agents/context/deliberation-T-289.json" <<'EOF'
{"verdict": "SIN_REVISOR", "objections": [], "corrections": []}
EOF
# Cambio en archivo de la caja
echo "change" > "$R/allowed.txt"
git -C "$R" add allowed.txt
bash "$R/scripts/agent/close-task.sh" 2>&1
RC=$?
if [ $RC -ne 0 ]; then
  pass "T1 SIN_REVISOR bloquea cierre sin --override-reason (exit=$RC)"
else
  fail "T1 debería bloquear con SIN_REVISOR, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T2: SIN_REVISOR permite cierre CON --override-reason "motivo" + ledger
# ------------------------------------------------------------------------------
echo "=== T2: SIN_REVISOR permite con --override-reason + registra en ledger ==="
R=$(mk_repo)
cat > "$R/.agents/context/deliberation-T-289.json" <<'EOF'
{"verdict": "SIN_REVISOR", "objections": [], "corrections": []}
EOF
echo "change" > "$R/allowed.txt"
git -C "$R" add allowed.txt
LEDGER="$R/.agents/context/bypass-ledger-test.jsonl"
BYPASS_LEDGER_FILE="$LEDGER" bash "$R/scripts/agent/close-task.sh" --override-reason "operador autoriza cierre sin revisor" 2>&1
RC=$?
if [ $RC -eq 0 ] && [ -f "$LEDGER" ]; then
  ENTRY=$(cat "$LEDGER")
  if echo "$ENTRY" | grep -q '"source": "close-task-override"' && \
     echo "$ENTRY" | grep -q '"reason": "operador autoriza cierre sin revisor"' && \
     echo "$ENTRY" | grep -q '"task_id": "T-289"'; then
    pass "T2 cierre con --override-reason pasa y registra bypass en ledger"
  else
    fail "T2 ledger entry incorrecta: $ENTRY"
  fi
else
  fail "T2 debería pasar con --override-reason (rc=$RC, ledger=$([ -f "$LEDGER" ] && echo yes || echo no))"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T3: --override-reason vacío -> rechazo
# ------------------------------------------------------------------------------
echo "=== T3: --override-reason vacío rechaza ==="
R=$(mk_repo)
cat > "$R/.agents/context/deliberation-T-289.json" <<'EOF'
{"verdict": "SIN_REVISOR", "objections": [], "corrections": []}
EOF
echo "change" > "$R/allowed.txt"
git -C "$R" add allowed.txt
bash "$R/scripts/agent/close-task.sh" --override-reason "" 2>&1
RC=$?
if [ $RC -ne 0 ]; then
  pass "T3 --override-reason vacío rechaza (exit=$RC)"
else
  fail "T3 debería rechazar motivo vacío, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T4: --override-reason SIN SIN_REVISOR -> no necesario, no registra bypass
# ------------------------------------------------------------------------------
echo "=== T4: Sin SIN_REVISOR, --override-reason no hace nada especial ==="
R=$(mk_repo)
# Deliberation con CONSENSO (PASS)
cat > "$R/.agents/context/deliberation-T-289.json" <<'EOF'
{"verdict": "CONSENSO", "objections": [], "corrections": []}
EOF
echo "change" > "$R/allowed.txt"
git -C "$R" add allowed.txt
LEDGER="$R/.agents/context/bypass-ledger-test.jsonl"
BYPASS_LEDGER_FILE="$LEDGER" bash "$R/scripts/agent/close-task.sh" --override-reason "motivo cualquiera" 2>&1
RC=$?
# Debe pasar (CONSENSO permite cierre normal)
# El ledger NO debe tener entrada de close-task-override (o no debe crearse ledger)
if [ $RC -eq 0 ]; then
  if [ ! -f "$LEDGER" ] || ! grep -q "close-task-override" "$LEDGER" 2>/dev/null; then
    pass "T4 sin SIN_REVISOR pasa sin registrar bypass de override"
  else
    fail "T4 no debería registrar bypass sin SIN_REVISOR: $(cat "$LEDGER" 2>/dev/null)"
  fi
else
  fail "T4 debería pasar con CONSENSO, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T5: Commit message incluye el motivo del override
# ------------------------------------------------------------------------------
echo "=== T5: Commit message incluye motivo del override ==="
R=$(mk_repo)
cat > "$R/.agents/context/deliberation-T-289.json" <<'EOF'
{"verdict": "SIN_REVISOR", "objections": [], "corrections": []}
EOF
echo "change" > "$R/allowed.txt"
git -C "$R" add allowed.txt
LEDGER="$R/.agents/context/bypass-ledger-test.jsonl"
BYPASS_LEDGER_FILE="$LEDGER" bash "$R/scripts/agent/close-task.sh" --override-reason "motivo de prueba para commit" 2>&1
RC=$?
if [ $RC -eq 0 ]; then
  # Verificar mensaje del último commit
  MSG=$(git -C "$R" log -1 --pretty=%B)
  if echo "$MSG" | grep -q "motivo de prueba para commit"; then
    pass "T5 commit message incluye motivo del override"
  else
    fail "T5 commit message no incluye motivo: $MSG"
  fi
else
  fail "T5 exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T6: Sin deliberation file (ausente) -> SIN_REVISOR implícito bloquea
# ------------------------------------------------------------------------------
echo "=== T6: Deliberation ausente -> SIN_REVISOR implícito bloquea ==="
R=$(mk_repo)
# NO crear deliberation file
echo "change" > "$R/allowed.txt"
git -C "$R" add allowed.txt
bash "$R/scripts/agent/close-task.sh" 2>&1
RC=$?
if [ $RC -ne 0 ]; then
  pass "T6 deliberation ausente bloquea (exit=$RC)"
else
  fail "T6 debería bloquear sin deliberation, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T7: Con deliberation ausente, --override-reason permite + ledger
# ------------------------------------------------------------------------------
echo "=== T7: Deliberation ausente + --override-reason permite + ledger ==="
R=$(mk_repo)
# NO crear deliberation file
echo "change" > "$R/allowed.txt"
git -C "$R" add allowed.txt
LEDGER="$R/.agents/context/bypass-ledger-test.jsonl"
BYPASS_LEDGER_FILE="$LEDGER" bash "$R/scripts/agent/close-task.sh" --override-reason "sin deliberation, operador autoriza" 2>&1
RC=$?
if [ $RC -eq 0 ] && [ -f "$LEDGER" ]; then
  ENTRY=$(cat "$LEDGER")
  if echo "$ENTRY" | grep -q '"source": "close-task-override"' && \
     echo "$ENTRY" | grep -q '"reason": "sin deliberation, operador autoriza"'; then
    pass "T7 sin deliberation + override pasa y registra bypass"
  else
    fail "T7 ledger incorrecta: $ENTRY"
  fi
else
  fail "T7 debería pasar con override, rc=$RC ledger=$([ -f "$LEDGER" ] && echo yes || echo no)"
fi
cleanup_repo "$R"

echo "======================================================"
echo "  RESULTADO FINAL DE TESTS:"
echo "  PASS = $PASS_COUNT"
echo "  FAIL = $FAIL_COUNT"
echo "======================================================"
if [ "$FAIL_COUNT" -eq 0 ]; then
  exit 0
else
  exit 1
fi
