#!/usr/bin/env bash
# ==============================================================================
# test-session-start.sh — Pruebas para session-start.sh
# ==============================================================================
# Pruebas:
#   bash tests/test-session-start.sh
#   bash tests/test-session-start.sh --role-check
#   bash tests/test-session-start.sh --confirm
#   bash tests/test-session-start.sh --single-norm
#   bash tests/test-session-start.sh --origin-check
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"  # desde tests/ hasta el proyecto raíz
LOCK_FILE="$ROOT_DIR/.agent-session.lock"

# Parse flags
ROLE_CHECK=false
CONFIRM=false
SINGLE_NORM=false
ORIGIN_CHECK=false

for arg in "$@"; do
  case "$arg" in
    --role-check)   ROLE_CHECK=true ;;
    --confirm)      CONFIRM=true ;;
    --single-norm)  SINGLE_NORM=true ;;
    --origin-check) ORIGIN_CHECK=true ;;
  esac
done

# Función para validar JSON (extrayendo solo la línea JSON)
validate_json() {
  local json="$1"
  local json_line=$(echo "$json" | grep '^{' | head -1)
  if [ -z "$json_line" ]; then
    echo "❌ No se encontró línea JSON en la salida"
    echo "Salida completa: $json"
    exit 1
  fi
  if ! echo "$json_line" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json_line"
    exit 1
  fi
}

clean_lock() {
  rm -f "$LOCK_FILE"
}

# Construir flags
FLAGS=""
if [ "$ROLE_CHECK" = true ]; then FLAGS="$FLAGS --role-check"; fi
if [ "$CONFIRM" = true ]; then FLAGS="$FLAGS --confirm"; fi
if [ "$SINGLE_NORM" = true ]; then FLAGS="$FLAGS --single-norm"; fi
if [ "$ORIGIN_CHECK" = true ]; then FLAGS="$FLAGS --origin-check"; fi

# Ejecutar prueba con flags
clean_lock
JSON=$(bash "$ROOT_DIR/scripts/agent/session-start.sh" $FLAGS 2>&1)
echo "=== session-start.sh $FLAGS ==="
echo "Salida JSON:"
echo "$JSON"
validate_json "$JSON"
echo "✅ JSON válido"

# Verificar campos del JSON
JSON_LINE=$(echo "$JSON" | grep '^{' | head -1)
if echo "$JSON_LINE" | jq -e '.rol' >/dev/null 2>&1; then
  echo "✅ Campo 'rol' presente"
else
  echo "❌ Campo 'rol' ausente"
  exit 1
fi
if echo "$JSON_LINE" | jq -e '.sprint' >/dev/null 2>&1; then
  echo "✅ Campo 'sprint' presente"
else
  echo "❌ Campo 'sprint' ausente"
  exit 1
fi
if echo "$JSON_LINE" | jq -e '.regimen' >/dev/null 2>&1; then
  echo "✅ Campo 'regimen' presente"
else
  echo "❌ Campo 'regimen' ausente"
  exit 1
fi
if echo "$JSON_LINE" | jq -e '.siguiente_tarea' >/dev/null 2>&1; then
  echo "✅ Campo 'siguiente_tarea' presente"
else
  echo "❌ Campo 'siguiente_tarea' ausente"
  exit 1
fi
if echo "$JSON_LINE" | jq -e '.regla_despacho' >/dev/null 2>&1; then
  echo "✅ Campo 'regla_despacho' presente"
else
  echo "❌ Campo 'regla_despacho' ausente"
  exit 1
fi

clean_lock
echo "✅ Prueba de session-start.sh completada: JSON 1 línea con todos los campos"
