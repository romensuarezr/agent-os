#!/usr/bin/env bash
# ==============================================================================
# test-close-classify.sh — Pruebas para clasificación de implementación
# ==============================================================================
# Pruebas:
#   bash tests/test-close-classify.sh --propose-delete
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$ROOT_DIR"

validate_json() {
  local json="$1"
  if ! echo "$json" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json"
    exit 1
  fi
}

echo "=== Test: test-close-classify.sh --propose-delete ==="

# Test 1: Verificar que close-session.sh clasifica implementación
echo "Verificando clasificación de implementación..."
JSON=$(bash scripts/agent/close-session.sh --classify --json 2>&1 || true)
echo "Salida JSON:"
echo "$JSON"
validate_json "$JSON"

# Verificar que la clasificación sea "implementation-left" (no limpia)
CLASSIFICATION=$(echo "$JSON" | jq -r '.classification' 2>/dev/null || echo "clean")
if [ "$CLASSIFICATION" = "clean" ]; then
  echo "❌ Implementación ya está limpia - no se puede proponer borrado"
  exit 1
fi

echo "✅ Implementación clasificada como: $CLASSIFICATION"
echo "✅ Prueba de test-close-classify.sh --propose-delete completada"
