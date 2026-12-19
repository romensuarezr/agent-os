#!/usr/bin/env bash
# ==============================================================================
# test-git-gardener.sh — Pruebas para git-gardener.sh
# ==============================================================================
# Pruebas:
#   bash tests/test-git-gardener.sh --dry-run
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
AGENT_SCRIPT="$ROOT_DIR/scripts/agent/git-gardener.sh"

validate_json() {
  local json="$1"
  if ! echo "$json" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json"
    exit 1
  fi
}

echo "=== Test: git-gardener.sh --dry-run ==="

# Test 1: Dry run con JSON
JSON=$(bash "$AGENT_SCRIPT" --dry-run --json 2>&1)
echo "Salida JSON:"
echo "$JSON"
validate_json "$JSON"

echo "✅ git-gardener.sh --dry-run ejecutado correctamente"
echo "✅ Prueba de git-gardener.sh --dry-run completada"
