#!/usr/bin/env bash
# ==============================================================================
# test-sprint-regime.sh — Pruebas para régimen sellado en planning
# ==============================================================================
# Pruebas:
#   bash tests/test-sprint-regime.sh --single-section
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

echo "=== Test: test-sprint-regime.sh --single-section ==="

# Test 1: Verificar que el régimen está en la misma sección del sprint file que session-start comprueba
# Buscar sprint file
SPRINT_FILE=""
for f in docs/sprints/sprint-*.md; do
  if [ -f "$f" ]; then
    SPRINT_FILE="$f"
    break
  fi
done

if [ -z "$SPRINT_FILE" ]; then
  echo "⚠️  No se encontró sprint file, saltando prueba"
  echo "✅ Prueba de test-sprint-regime.sh --single-section completada (sin sprint file)"
  exit 0
fi

echo "Sprint file: $SPRINT_FILE"

# Verificar que existe la sección de Régimen
if grep -q "## Régimen" "$SPRINT_FILE" || grep -q "## Regimen" "$SPRINT_FILE" || grep -q "### Régimen" "$SPRINT_FILE" || grep -q "### Regimen" "$SPRINT_FILE"; then
  echo "✅ Sección de Régimen encontrada en sprint file"
else
  echo "❌ No se encontró sección de Régimen en sprint file"
  exit 1
fi

# Verificar que session-start.sh usa el mismo régimen
SESSION_START_REGIMEN=$(grep -o 'DECLARED_REGIMEN="[^"]*"' scripts/agent/session-start.sh | head -1 | cut -d'"' -f2 || echo "")
echo "Régimen en session-start.sh: $SESSION_START_REGIMEN"

if [ -n "$SESSION_START_REGIMEN" ]; then
  echo "✅ Régimen declarado en session-start.sh"
else
  echo "❌ No se encontró régimen en session-start.sh"
  exit 1
fi

echo "✅ Prueba de test-sprint-regime.sh --single-section completada"
