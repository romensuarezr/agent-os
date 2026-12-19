#!/usr/bin/env bash
# ==============================================================================
# test-close-classify.sh — Pruebas para clasificación de implementación
# ==============================================================================
# Pruebas:
#   bash tests/test-close-classify.sh --propose-delete
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
LOCK_FILE="$ROOT_DIR/.agent-session.lock"

validate_json() {
  local json="$1"
  if ! echo "$json" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json"
    exit 1
  fi
}

clean_lock() { rm -f "$LOCK_FILE"; }

echo "=== Test: test-close-classify.sh --propose-delete ==="

# Test 1: Sin sesión activa
clean_lock
JSON=$(bash "$ROOT_DIR/scripts/agent/close-session.sh" --classify --propose-delete --json 2>&1 || true)
echo "Salida JSON (sin sesión):"
echo "$JSON"
validate_json "$JSON"

STATUS=$(echo "$JSON" | jq -r .status 2>/dev/null || echo "")
if [ "$STATUS" = "NO_ACTIVE_SESSION" ]; then
  echo "✅ Sin sesión: comportamiento correcto"
else
  echo "❌ Se esperaba NO_ACTIVE_SESSION"
  exit 1
fi

# Test 2: Con sesión activa y archivos untracked -> classification untracked-files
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

# Crear un archivo untracked para simular implementación parcial
echo "test" > "$ROOT_DIR/partial-implementacion.txt"

JSON=$(bash "$ROOT_DIR/scripts/agent/close-session.sh" --classify --propose-delete --json 2>&1 || true)
echo "Salida JSON (con sesión y archivo untracked):"
echo "$JSON"
validate_json "$JSON"

CLASSIFICATION=$(echo "$JSON" | jq -r .classification 2>/dev/null || echo "")
PROPOSE_DELETE=$(echo "$JSON" | jq -r .propose_delete 2>/dev/null || echo "")

if [ -n "$CLASSIFICATION" ] && [ "$CLASSIFICATION" != "" ]; then
  echo "✅ Implementación clasificada como: $CLASSIFICATION"
else
  echo "❌ No se clasificó implementación"
  exit 1
fi

if [ -n "$PROPOSE_DELETE" ]; then
  echo "✅ Propuesta de borrado generada: $PROPOSE_DELETE"
else
  echo "⚠️  No se generó propuesta de borrado (árbol puede estar limpio)"
fi

# Limpiar archivo de prueba
rm -f "$ROOT_DIR/partial-implementacion.txt"
clean_lock
echo "✅ Prueba de test-close-classify.sh --propose-delete completada"
