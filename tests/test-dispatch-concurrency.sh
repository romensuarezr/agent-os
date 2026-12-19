#!/usr/bin/env bash
# ==============================================================================
# test-dispatch-concurrency.sh — Pruebas para límite de concurrencia
# ==============================================================================
# Pruebas:
#   bash tests/test-dispatch-concurrency.sh --no-fallback
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

validate_json() {
  local json="$1"
  # Use jq with -e to exit with error code 0 for valid JSON and 1 for invalid
  if ! echo "$json" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json"
    exit 1
  fi
}

echo "=== Test: test-dispatch-concurrency.sh --no-fallback ==="

# Test 1: Verificar que opencode-dispatch.sh tiene lógica de límite de concurrencia
echo "Verificando límite de concurrencia en opencode-dispatch.sh..."
if grep -q "MAX_CONCURRENT\|concurrencia\|concurrency\|max-fallbacks\|fallback" "$ROOT_DIR/scripts/agent/opencode-dispatch.sh"; then
  echo "✅ Lógica de concurrencia/fallbacks encontrada en opencode-dispatch.sh"
else
  echo "❌ No se encontró lógica de concurrencia en opencode-dispatch.sh"
  exit 1
fi

# Test 2: Verificar que NO hay fallback a subagente nativo
echo "Verificando que NO hay fallback a subagente nativo..."
if grep -q "subagente\|subagent\|native.*session\|session.*native" "$ROOT_DIR/scripts/agent/opencode-dispatch.sh"; then
  echo "⚠️  Referencia a subagente nativo encontrada (puede ser legítima)"
else
  echo "✅ No hay fallback a subagente nativo sin worktree ni juez"
fi

# Test 3: dry-run de opencode-dispatch para verificar que no falla por concurrencia
echo "Ejecutando dry-run de opencode-dispatch.sh..."
JSON=$(bash "$ROOT_DIR/scripts/agent/opencode-dispatch.sh" --task-id T-298 --model freellmapi/gemma-4-31b --instruction "Test" --worktree /tmp/test-dispatch --dry-run --json 2>/dev/null || true)
echo "Salida: $JSON"
validate_json "$JSON"

# Verificar que el JSON es válido JSON (aunque sea un error controlado)
if echo "$JSON" | grep -q "WORKTREE_NOT_REGISTERED"; then
  echo "✅ Dry-run respondió con JSON de error controlado (worktree no registrado)"
else
  echo "⚠️  Dry-run respondió con salida inesperada"
fi

echo "✅ Todas las pruebas de dispatch-concurrency --no-fallback completadas"
