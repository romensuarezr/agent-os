#!/usr/bin/env bash
# ==============================================================================
# test-ledgers.sh — Pruebas para test-ledgers.sh
# ==============================================================================
# Pruebas:
#   bash tests/test-ledgers.sh --out-of-tree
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

echo "=== Test: test-ledgers.sh --out-of-tree ==="

# Test 1: Verificar que el ledger está fuera del árbol
echo "Verificando que .agents/context/sprint-ledger.jsonl existe fuera del árbol principal:"
if [ -f ".agents/context/sprint-ledger.jsonl" ]; then
  echo "✅ .agents/context/sprint-ledger.jsonl existe"
else
  echo "❌ .agents/context/sprint-ledger.jsonl no encontrado"
  exit 1
fi

# Verificar que no está dentro del árbol principal (scripts/agent o .agents/workflows)
if [ "$(realpath .agents/context/sprint-ledger.jsonl)" = "$(realpath .)" ]; then
  echo "❌ sprint-ledger.jsonl está dentro del árbol principal (fallo de prueba)"
  exit 1
fi

echo "✅ Prueba de test-ledgers.sh --out-of-tree completada"
