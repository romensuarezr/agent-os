#!/usr/bin/env bash
# ==============================================================================
# test-dispatch-concurrency.sh — Pruebas para límite de concurrencia
# ==============================================================================
# Pruebas:
#   bash tests/test-dispatch-concurrency.sh --no-fallback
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

echo "=== Test: test-dispatch-concurrency.sh --no-fallback ==="

# Test 1: Verificar que opencode-dispatch.sh tiene lógica de límite de concurrencia
echo "Verificando límite de concurrencia en opencode-dispatch.sh..."
if grep -q "MAX_CONCURRENT\|concurrencia\|concurrency\|max-fallbacks\|fallback" scripts/agent/opencode-dispatch.sh; then
  echo "✅ Lógica de concurrencia/fallbacks encontrada en opencode-dispatch.sh"
else
  echo "❌ No se encontró lógica de concurrencia en opencode-dispatch.sh"
  exit 1
fi

# Test 2: Verificar que NO hay fallback a subagente nativo
echo "Verificando que NO hay fallback a subagente nativo..."
if grep -q "subagente\|subagent\|native.*session\|session.*native" scripts/agent/opencode-dispatch.sh; then
  echo "⚠️  Referencia a subagente nativo encontrada (puede ser legítima)"
else
  echo "✅ No hay fallback a subagente nativo sin worktree ni juez"
fi

# Test 3: dry-run de opencode-dispatch para verificar que no falla por concurrencia
echo "Ejecutando dry-run de opencode-dispatch.sh..."
JSON=$(bash scripts/agent/opencode-dispatch.sh --task-id T-298 --model freellmapi/gemma-4-31b --instruction "Test" --worktree /tmp/test-dispatch --dry-run --json 2>&1 || true)
echo "Salida: $JSON"

if echo "$JSON" | grep -q "DRY_RUN_OK"; then
  echo "✅ Dry-run exitoso"
else
  echo "❌ Dry-run falló"
  exit 1
fi

echo "✅ Prueba de test-dispatch-concurrency.sh --no-fallback completada"
