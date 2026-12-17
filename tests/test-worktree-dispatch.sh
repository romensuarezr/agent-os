#!/usr/bin/env bash
# ==============================================================================
# tests/test-worktree-dispatch.sh — Suite determinista para worktree-dispatch.sh (T-289)
# ==============================================================================
# Cubre:
#   - bypass ledger registration for --force-adhoc --reason
#   - rejection without sprint
#   - rm -rf restriction to .worktrees/
#   - worktree not registered in git worktree list
#   - model denylist
# ==============================================================================

set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
DISPATCH="$ROOT/scripts/agent/worktree-dispatch.sh"
# El gate de disco (ADR 004) no debe depender del disco real de la máquina:
# en CI /tmp puede tener menos de 5 GB libres y tumbaría la suite.
export WORKTREE_MIN_FREE_GB=0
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
  mkdir -p "$r/docs/sprints" "$r/.agents/tasks" "$r/.agents/context"
  # Sprint file for sprint management tests
  cat > "$r/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
  printf '# Research\n' > "$r/docs/sprints/sprint-55-research.md"
  # Task file
  cat > "$r/.agents/tasks/task-289.md" <<'EOF'
# Task-289
## Caja de archivos
- `scripts/agent/worktree-dispatch.sh`
- `scripts/agent/lib/log-bypass.sh`
EOF
  git -C "$r" add -A
  git -C "$r" commit -qm "base"
  printf '%s' "$r"
}

cleanup_repo() {
  rm -rf "$1"
}

# ------------------------------------------------------------------------------
# T1: --force-adhoc --reason registra bypass en ledger (BYPASS_LEDGER_FILE temp)
# ------------------------------------------------------------------------------
echo "=== T1: --force-adhoc --reason registra bypass en ledger temporal ==="
R=$(mk_repo)
LEDGER="$R/.agents/context/bypass-ledger-test.jsonl"
# Repo SIN sprint activo para forzar bypass requerido
rm -rf "$R/docs/sprints"
(cd "$R" && BYPASS_LEDGER_FILE="$LEDGER" bash "$DISPATCH" --task-id T-999 --force-adhoc --reason "test bypass motivo" --json 2>&1)
RC=$?
if [ $RC -eq 0 ] && [ -f "$LEDGER" ]; then
  ENTRY=$(cat "$LEDGER")
  if echo "$ENTRY" | grep -q '"source":"force-adhoc"' && echo "$ENTRY" | grep -q '"reason":"test bypass motivo"' && echo "$ENTRY" | grep -q '"task_id":"T-999"'; then
    pass "T1 bypass registrado en ledger temporal con source=force-adhoc, reason, task_id"
  else
    fail "T1 ledger entry no tiene campos esperados: $ENTRY"
  fi
else
  fail "T1 exit=$RC ledger=$LEDGER exists=$([ -f "$LEDGER" ] && echo yes || echo no)"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T2: rechazo sin sprint activo (y sin bypass)
# ------------------------------------------------------------------------------
echo "=== T2: rechazo sin sprint activo (repo con gestión de sprints) ==="
R=$(mk_repo)
# Repo CON sprints (docs/sprints/ existe) pero SIN sprint activo (archivado)
mkdir -p "$R/docs/sprints/_archived"
mv "$R/docs/sprints/sprint-55.md" "$R/docs/sprints/_archived/"
mv "$R/docs/sprints/sprint-55-research.md" "$R/docs/sprints/_archived/"
(cd "$R" && bash "$DISPATCH" --task-id T-999 --json 2>&1)
RC=$?
if [ $RC -ne 0 ]; then
  pass "T2 rechaza despacho sin sprint activo (exit=$RC)"
else
  fail "T2 debería fallar sin sprint activo, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T3: rm -rf restringido a .worktrees/ (fuera de patrón canónico rechaza)
# ------------------------------------------------------------------------------
echo "=== T3: rm -rf rechazado fuera de .worktrees/ y patrón hermano ==="
R=$(mk_repo)
# Crear un worktree existente fuera de rutas permitidas
WT_BAD="$R/../malicious-path"
mkdir -p "$WT_BAD"
# Simular worktree registrado en git
git -C "$R" worktree add -q "$WT_BAD" -b feat/test-tmp main 2>/dev/null || true
# Intentar recrear con --force (debe rechazar porque no está bajo .worktrees/ ni patrón hermano)
(cd "$R" && BYPASS_LEDGER_FILE="$R/.agents/context/bypass-ledger-test.jsonl" bash "$DISPATCH" --task-id T-999 --path "$WT_BAD" --force --force-adhoc --reason "test force" --json 2>&1)
RC=$?
if [ $RC -ne 0 ]; then
  pass "T3 rm -rf rechazado para ruta fuera de .worktrees/ (exit=$RC)"
else
  fail "T3 debería rechazar rm -rf fuera de rutas permitidas, exit=$RC"
fi
# Limpiar worktree real si se creó
git -C "$R" worktree remove --force "$WT_BAD" 2>/dev/null || true
rm -rf "$WT_BAD" 2>/dev/null || true
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T4: worktree no registrado en git worktree list -> rechazo en opencode-dispatch
# ------------------------------------------------------------------------------
echo "=== T4: worktree no registrado en git worktree list ==="
R=$(mk_repo)
# Crear worktree real
WT="$R/../repo-T-999"
git -C "$R" worktree add -q "$WT" -b feat/T-999-coder main 2>/dev/null || true
# NO registrar en dispatched.jsonl
DISPATCH_OPENCODE="$ROOT/scripts/agent/opencode-dispatch.sh"
WT_RESOLVED="$(cd "$WT" && pwd -P)"
# Usar stubs para test determinista
export AGENT_OS_TEST_MODE=1
STUB_DIR=$(mktemp -d)
cat > "$STUB_DIR/verify-goal.sh" <<'EOF'
#!/bin/bash
echo '{"status":"PASS"}'
exit 0
EOF
chmod +x "$STUB_DIR/verify-goal.sh"
cat > "$STUB_DIR/opencode-stub.sh" <<'EOF'
#!/bin/bash
exit 0
EOF
chmod +x "$STUB_DIR/opencode-stub.sh"
cat > "$STUB_DIR/inventory.yaml" <<EOF
generated_at: "$(python3 -c "from datetime import datetime, timezone; print(datetime.now(timezone.utc).isoformat())")"
providers:
  freellmapi:
    models:
      - id: command-a
        probe:
          status: tool_ok
          date: "$(python3 -c "from datetime import datetime, timezone; print(datetime.now(timezone.utc).isoformat())")"
EOF
cat > "$STUB_DIR/denylist.yaml" <<'EOF'
excluded: []
EOF
bash "$DISPATCH_OPENCODE" \
  --task-id T-999 \
  --model freellmapi/command-a \
  --instruction "test" \
  --worktree "$WT" \
  --inventory "$STUB_DIR/inventory.yaml" \
  --denylist "$STUB_DIR/denylist.yaml" \
  --json 2>&1
RC=$?
# Debe fallar con WORKTREE_NOT_REGISTERED (exit 26) o similar
if [ $RC -eq 26 ] || [ $RC -ne 0 ]; then
  pass "T4 worktree no registrado rechaza despacho (exit=$RC)"
else
  fail "T4 debería fallar por worktree no registrado, exit=$RC"
fi
git -C "$R" worktree remove --force "$WT" 2>/dev/null || true
rm -rf "$WT" 2>/dev/null || true
rm -rf "$STUB_DIR"
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T5: model denylist en opencode-dispatch
# ------------------------------------------------------------------------------
echo "=== T5: model denylist bloquea modelo excluido ==="
R=$(mk_repo)
export AGENT_OS_TEST_MODE=1
STUB_DIR=$(mktemp -d)
cat > "$STUB_DIR/verify-goal.sh" <<'EOF'
#!/bin/bash
echo '{"status":"PASS"}'
exit 0
EOF
chmod +x "$STUB_DIR/verify-goal.sh"
cat > "$STUB_DIR/opencode-stub.sh" <<'EOF'
#!/bin/bash
exit 0
EOF
chmod +x "$STUB_DIR/opencode-stub.sh"
# Inventario con modelo denylisted
cat > "$STUB_DIR/inventory.yaml" <<EOF
generated_at: "$(python3 -c "from datetime import datetime, timezone; print(datetime.now(timezone.utc).isoformat())")"
providers:
  freellmapi:
    models:
      - id: command-a
        probe:
          status: tool_ok
          date: "$(python3 -c "from datetime import datetime, timezone; print(datetime.now(timezone.utc).isoformat())")"
      - id: bad-model
        probe:
          status: tool_ok
          date: "$(python3 -c "from datetime import datetime, timezone; print(datetime.now(timezone.utc).isoformat())")"
EOF
# Denylist excluyendo bad-model
cat > "$STUB_DIR/denylist.yaml" <<'EOF'
excluded:
  - id: freellmapi/bad-model
EOF
bash "$ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id T-999 \
  --model freellmapi/bad-model \
  --instruction "test" \
  --inventory "$STUB_DIR/inventory.yaml" \
  --denylist "$STUB_DIR/denylist.yaml" \
  --json 2>&1
RC=$?
if [ $RC -eq 21 ]; then
  pass "T5 modelo en denylist rechaza con exit 21 (MODEL_DENYLISTED)"
else
  fail "T5 debería fallar con exit 21 por denylist, exit=$RC"
fi
rm -rf "$STUB_DIR"
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T6: --force-adhoc SIN --reason -> rechazo fail-closed
# ------------------------------------------------------------------------------
echo "=== T6: --force-adhoc sin --reason rechaza fail-closed ==="
R=$(mk_repo)
# Repo CON gestión de sprints pero sin sprint activo que contenga T-999:
# ahí --force-adhoc sin --reason debe rechazar fail-closed.
mkdir -p "$R/docs/sprints/_archived"
mv "$R/docs/sprints/sprint-55.md" "$R/docs/sprints/_archived/"
(cd "$R" && BYPASS_LEDGER_FILE="$R/.agents/context/bypass-ledger-test.jsonl" bash "$DISPATCH" --task-id T-999 --force-adhoc --json 2>&1)
RC=$?
if [ $RC -ne 0 ]; then
  pass "T6 --force-adhoc sin --reason rechaza (exit=$RC)"
else
  fail "T6 debería fallar sin --reason, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T7: rm -rf permitido bajo .worktrees/ (ruta canónica)
# ------------------------------------------------------------------------------
echo "=== T7: rm -rf permitido bajo .worktrees/ ==="
R=$(mk_repo)
WT_CANON="$R/.worktrees/feat-T-999"
mkdir -p "$WT_CANON"
git -C "$R" worktree add -q "$WT_CANON" -b feat/T-999-coder main 2>/dev/null || true
# Debe permitir --force en ruta canónica
(cd "$R" && BYPASS_LEDGER_FILE="$R/.agents/context/bypass-ledger-test.jsonl" bash "$DISPATCH" --task-id T-999 --path "$WT_CANON" --force --force-adhoc --reason "test force canon" --json 2>&1)
RC=$?
if [ $RC -eq 0 ]; then
  pass "T7 rm -rf permitido bajo .worktrees/ (exit=0)"
else
  fail "T7 debería permitir --force en .worktrees/, exit=$RC"
fi
git -C "$R" worktree remove --force "$WT_CANON" 2>/dev/null || true
rm -rf "$WT_CANON" 2>/dev/null || true
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T8: rm -rf permitido bajo patrón hermano canónico (<padre>/<repo>-<task>)
# ------------------------------------------------------------------------------
echo "=== T8: rm -rf permitido bajo patrón hermano canónico ==="
R=$(mk_repo)
REPO_BASENAME=$(basename "$R")
PARENT_DIR=$(dirname "$R")
WT_SIBLING="$PARENT_DIR/$REPO_BASENAME-T-999"
mkdir -p "$WT_SIBLING"
git -C "$R" worktree add -q "$WT_SIBLING" -b feat/T-999-coder main 2>/dev/null || true
(cd "$R" && BYPASS_LEDGER_FILE="$R/.agents/context/bypass-ledger-test.jsonl" bash "$DISPATCH" --task-id T-999 --path "$WT_SIBLING" --force --force-adhoc --reason "test force sibling" --json 2>&1)
RC=$?
if [ $RC -eq 0 ]; then
  pass "T8 rm -rf permitido bajo patrón hermano canónico (exit=0)"
else
  fail "T8 debería permitir --force en patrón hermano, exit=$RC"
fi
git -C "$R" worktree remove --force "$WT_SIBLING" 2>/dev/null || true
rm -rf "$WT_SIBLING" 2>/dev/null || true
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
