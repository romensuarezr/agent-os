#!/usr/bin/env bash
# ==============================================================================
# close-session.sh — Cierra la sesión de desarrollo actual de forma limpia
# ==============================================================================
# Uso:
#   bash scripts/agent/close-session.sh [--clean-tree] [--classify] [--json]
# 
# Opciones:
#   --clean-tree      Exige árbol limpio (sin cambios sin commitear) para cerrar.
#   --classify        Clasifica la implementación dejada en el árbol.
#   --propose-delete  Propone borrar la implementación si el agente se paró.
#   --json            Emite JSON estricto en stdout.
#   -h, --help        Muestra esta ayuda.
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

CLEAN_TREE=false
CLASSIFY=false
PROPOSE_DELETE=false
JSON_MODE=false

for arg in "$@"; do
  case "$arg" in
    --clean-tree)    CLEAN_TREE=true ;;
    --classify)      CLASSIFY=true ;;
    --propose-delete) PROPOSE_DELETE=true ;;
    --json)          JSON_MODE=true ;;
    -h|--help)
      echo "Uso: bash scripts/agent/close-session.sh [--clean-tree] [--classify] [--propose-delete] [--json]"
      echo "  --clean-tree       Exige árbol limpio para cerrar"
      echo "  --classify         Clasifica implementación en árbol"
      echo "  --propose-delete   Propone borrar implementación si agente parado"
      echo "  --json             Emite JSON en stdout"
      exit 0
      ;;
  esac
done

LOCK_FILE=".agent-session.lock"

# Verificar si existe lock de sesión
if [ ! -f "$LOCK_FILE" ]; then
  if [ "$JSON_MODE" = true ]; then
    echo '{"status":"NO_ACTIVE_SESSION","message":"No hay sesión activa para cerrar"}'
  else
    echo "✅ No hay sesión activa para cerrar."
  fi
  exit 0
fi

# Leer estado del lock
SESSION_TASK=$(grep -o '"task"[[:space:]]*:[[:space:]]*"[^"]*"' "$LOCK_FILE" 2>/dev/null | grep -o '"[^"]*"$' | tr -d '"' || echo "desconocida")
SESSION_SPRINT=$(grep -o '"sprint"[[:space:]]*:[[:space:]]*"[^"]*"' "$LOCK_FILE" 2>/dev/null | grep -o '"[^"]*"$' | tr -d '"' || echo "")
SESSION_STATUS=$(grep -o '"status"[[:space:]]*:[[:space:]]*"[^"]*"' "$LOCK_FILE" 2>/dev/null | grep -o '"[^"]*"$' | tr -d '"' || echo "")

# Verificar árbol limpio si se exige
if [ "$CLEAN_TREE" = true ]; then
  if [ -n "$(git status --porcelain=v1 2>/dev/null)" ]; then
    if [ "$JSON_MODE" = true ]; then
      echo '{"status":"DIRTY_TREE","message":"Working tree no está limpio","task":"'"$SESSION_TASK"'"}'
    else
      echo "❌ Working tree no está limpio. Commitea o stashea cambios antes de cerrar."
      git status --porcelain=v1
    fi
    exit 1
  fi
fi

# Clasificar implementación si se solicita
CLASSIFICATION=""
if [ "$CLASSIFY" = true ] || [ "$PROPOSE_DELETE" = true ]; then
  if [ -n "$(git status --porcelain=v1 2>/dev/null | grep -v '^??' || true)" ]; then
    CLASSIFICATION="implementation-left"
  elif [ -n "$(git status --porcelain=v1 2>/dev/null | grep '^??' || true)" ]; then
    CLASSIFICATION="untracked-files"
  else
    CLASSIFICATION="clean"
  fi
fi

# Proponer borrado si se solicita
PROPOSE_DELETE_MSG=""
if [ "$PROPOSE_DELETE" = true ] && [ "$CLASSIFICATION" != "clean" ]; then
  PROPOSE_DELETE_MSG="Se propone borrar la implementación parcial dejada en el árbol (rama: $(git rev-parse --abbrev-ref HEAD))."
fi

# Actualizar lock a closed
if command -v jq >/dev/null 2>&1; then
  jq --arg status "closed" \
     --arg closed "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
     '.status = $status | .closed = $closed' "$LOCK_FILE" > "$LOCK_FILE.tmp" && mv "$LOCK_FILE.tmp" "$LOCK_FILE"
else
  # Fallback sin jq
  sed -i 's/"status"[[:space:]]*:[[:space:]]*"[^"]*"/"status": "closed"/' "$LOCK_FILE"
  sed -i "s/\"closed\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"closed\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"/" "$LOCK_FILE"
fi

# Emitir resultado
if [ "$JSON_MODE" = true ]; then
  cat <<JEOF
{
  "status": "CLOSED",
  "task": "$SESSION_TASK",
  "sprint": "$SESSION_SPRINT",
  "classification": "$CLASSIFICATION",
  "propose_delete": "$PROPOSE_DELETE_MSG"
}
JEOF
else
  echo "✅ Sesión cerrada: $SESSION_TASK ($SESSION_SPRINT)"
  [ -n "$CLASSIFICATION" ] && echo "📊 Clasificación: $CLASSIFICATION"
  [ -n "$PROPOSE_DELETE_MSG" ] && echo "🗑️  $PROPOSE_DELETE_MSG"
fi

exit 0
