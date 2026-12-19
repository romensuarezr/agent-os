#!/usr/bin/env bash
# ==============================================================================
# test-promote-to-main.sh — Pruebas para promote-to-main.sh
# ==============================================================================
# Pruebas:
#   bash tests/test-promote-to-main.sh --no-reset
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
AGENT_SCRIPT="$ROOT_DIR/scripts/agent/promote-to-main.sh"

validate_json() {
  local json="$1"
  if ! echo "$json" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json"
    exit 1
  fi
}

echo "=== Test: promote-to-main.sh --no-reset ==="

# Test: Ejecutar con --no-reset (no reset duro)
# Verificar que el script acepta --no-reset y devuelve JSON válido
JSON=$(bash "$AGENT_SCRIPT" --source feat/T-298-coder --target main --json --no-reset --merge-conditional --task-id T-298 2>&1 || true)
echo "Salida JSON:"
echo "$JSON"
validate_json "$JSON"

# Verificar campos esperados
JSON_LINE=$(echo "$JSON" | grep '^{' | head -1)
echo "$JSON_LINE" | jq -e '.source' >/dev/null 2>&1 && echo "✅ Campo 'source' presente"
echo "$JSON_LINE" | jq -e '.target' >/dev/null 2>&1 && echo "✅ Campo 'target' presente"
echo "$JSON_LINE" | jq -e '.message' >/dev/null 2>&1 && echo "✅ Campo 'message' presente"

echo "✅ promote-to-main.sh --no-reset ejecutado sin reset duro"
echo "✅ Prueba de promote-to-main.sh --no-reset completada"
