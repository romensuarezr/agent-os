#!/usr/bin/env bash
# ==============================================================================
# test-close-session.sh — Pruebas para close-session.sh
# ==============================================================================
# Pruebas:
#   bash tests/test-close-session.sh --clean-tree
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
AGENT_SCRIPT="$ROOT_DIR/scripts/agent/close-session.sh"

LOCK_FILE="$ROOT_DIR/.agent-session.lock"

clean_lock() { rm -f "$LOCK_FILE"; }

validate_json() {
  local json="$1"
  if ! echo "$json" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json"
    exit 1
  fi
}

echo "=== Test: close-session.sh --clean-tree ==="

# Test 1: Sin sesión activa (no hay lock, --clean-tree irrelevante)
JSON=$(bash "$AGENT_SCRIPT" --json 2>&1)
echo "Salida JSON:"
echo "$JSON"
validate_json "$JSON"

STATUS=$(echo "$JSON" | jq -r .status)
if [ "$STATUS" = "NO_ACTIVE_SESSION" ]; then
  echo "✅ Sin sesión activa: comportamiento correcto"
else
  echo "❌ Se esperaba NO_ACTIVE_SESSION, got $STATUS"
  exit 1
fi

# Test 2: Con lock de sesión y --clean-tree en árbol sucio -> debe fallar con DIRTY_TREE
mkdir -p "$ROOT_DIR/.agents/context"
cat > "$LOCK_FILE" <<'LOCK'
{
  "task": "T-298",
  "sprint": "Sprint 56",
  "branch": "feat/T-298-coder",
  "worktree": "/tmp/test",
  "opened": "2026-12-18T10:00:00Z",
  "status": "open",
  "authorized_files": [],
  "regimen": "Tarea a tarea (Clásico)",
  "regla_despacho": "norma-unica"
}
LOCK

# Árbol está sucio (hay archivos untracked), así que --clean-tree debe fallar
JSON=$(bash "$AGENT_SCRIPT" --clean-tree --json 2>&1 || true)
echo "Salida JSON (con lock y --clean-tree en árbol sucio):"
echo "$JSON"
validate_json "$JSON"

STATUS=$(echo "$JSON" | jq -r .status)
if [ "$STATUS" = "DIRTY_TREE" ]; then
  echo "✅ --clean-tree correctamente detecta árbol sucio"
else
  echo "❌ Se esperaba DIRTY_TREE, got $STATUS"
  exit 1
fi

# Test 3: Sin --clean-tree, con lock, debería cerrar (aunque árbol sucio)
JSON=$(bash "$AGENT_SCRIPT" --json 2>&1)
echo "Salida JSON (cerrar sesión sin --clean-tree):"
echo "$JSON"
validate_json "$JSON"

STATUS=$(echo "$JSON" | jq -r .status)
if [ "$STATUS" = "CLOSED" ]; then
  echo "✅ Sesión cerrada correctamente"
else
  echo "❌ Se esperaba CLOSED, got $STATUS"
  exit 1
fi

clean_lock
echo "✅ Todas las pruebas de close-session.sh completadas"
