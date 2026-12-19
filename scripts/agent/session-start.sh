#!/usr/bin/env bash
# session-start.sh — Puerta única de arranque de sesión con evidencia JSON 1 línea.
# Devuelve: {"rol":"<rol>","sprint":"<sprint>","regimen":"<regimen>","siguiente_tarea":"<siguiente_tarea>","regla_despacho":"<regla>"}
# Rol declarado, el coordinador no implementa lógica.
# Uso: bash scripts/agent/session-start.sh [--role-check] [--confirm] [--single-norm] [--origin-check]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Variables declaradas (no configurables por el agente)
DECLARED_ROLE="Coder"
DECLARED_SPRINT="Sprint 56"
DECLARED_REGIMEN="Tarea a tarea (Clásico)"
DECLARED_SIGUIENTE_TAREFA="Ninguna (primera tarea del sprint)"
DECLARED_REGLA_DESPACHO="norma-unica"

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

# Helper: emitir JSON 1 línea
emit_json() {
  local rol="$1"
  local sprint="$2"
  local regimen="$3"
  local siguiente_tarea="$4"
  local regla_despacho="$5"
  printf '{"rol":"%s","sprint":"%s","regimen":"%s","siguiente_tarea":"%s","regla_despacho":"%s"}\n' \
    "$rol" "$sprint" "$regimen" "$siguiente_tarea" "$regla_despacho"
}

# Helper: informe de situación
inform_situation() {
  echo "=== Situación de sesión ==="
  echo "Rol declarado: $DECLARED_ROLE"
  echo "Sprint: $DECLARED_SPRINT"
  echo "Régimen: $DECLARED_REGIMEN"
  echo "Siguiente tarea: $DECLARED_SIGUIENTE_TAREFA"
  echo "Regla de despacho: $DECLARED_REGLA_DESPACHO"
  echo "==========================="
}

# Helper: confirmación antes de trabajar
request_confirmation() {
  if [ "$CONFIRM" = true ]; then
    echo "✅ Confirmación solicitada: proceder con la sesión."
    return 0
  fi
  # En modo no interactivo o cuando se solicita --confirm, aceptar
  if [ -t 0 ] && [ "$NON_INTERACTIVE" != "true" ]; then
    echo -n "¿Confirmar inicio de sesión? (S/n): "
    read -r response
    response="${response:-S}"
    response=$(echo "$response" | tr '[:upper:]' '[:lower:]')
    if [ "$response" = "s" ] || [ "$response" = "" ]; then
      echo "✅ Confirmación recibida: proceder con la sesión."
      return 0
    else
      echo "❌ Confirmación denegada. Abortando sesión."
      exit 1
    fi
  else
    echo "ℹ️  Modo no interactivo: se asume confirmación."
    return 0
  fi
}

# Helper: check de origin (consumido también por sprint-planning)
check_origin() {
  ORIGIN_URL=$(git config --get remote.origin.url 2>/dev/null || echo "")
  if [ -n "$ORIGIN_URL" ]; then
    echo "ℹ️  Origin URL: $ORIGIN_URL"
    # Verificar si hay desfase con origin/main (mismo que check-session.sh)
    if git rev-parse --verify origin/main >/dev/null 2>&1; then
      CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo '')
      BEHIND_COUNT="$(git rev-list --count HEAD..origin/main 2>/dev/null || echo 0)"
      if [ "$BEHIND_COUNT" -gt 0 ]; then
        echo "⚠️  Rama '$CURRENT_BRANCH' está $BEHIND_COUNT commits detrás de origin/main"
      fi
    fi
  else
    echo "⚠️  No se detectó remote origin."
  fi
}

# FASE 0: Detección de sesión anterior (adaptado de check-session.sh)
LOCK_FILE=".agent-session.lock"
if [ -f "$LOCK_FILE" ]; then
  STATUS=$(grep -o '"status"[[:space:]]*:[[:space:]]*"[^"]*"' "$LOCK_FILE" 2>/dev/null | grep -o '"[^"]*"$' | tr -d '"' || echo "")
  if [ "$STATUS" = "template" ] || [ -z "$STATUS" ]; then
    echo "NO_ACTIVE_SESSION"
    exit 0
  fi
  # Ya hay sesión activa - emitir JSON con estado actual
  if [ "$ROLE_CHECK" = true ]; then
    emit_json "$DECLARED_ROLE" "$DECLARED_SPRINT" "$DECLARED_REGIMEN" "$DECLARED_SIGUIENTE_TAREFA" "$DECLARED_REGLA_DESPACHO"
    exit 0
  fi
  echo "⚠️  Sesión anterior sin cerrar detectada."
  # Leer task, sprint, opened del lock para informar
  TASK_NAME=$(grep -o '"task"[[:space:]]*:[[:space:]]*"[^"]*"' "$LOCK_FILE" 2>/dev/null | grep -o '"[^"]*"$' | tr -d '"' || echo "desconocida")
  OPENED=$(grep -o '"opened"[[:space:]]*:[[:space:]]*:[[:space:]]*"[^"]*"' "$LOCK_FILE" 2>/dev/null | grep -o '"[^"]*"$' | tr -d '"' || echo "")
  echo "⚠️  Sesión anterior: [$TASK_NAME] desde [$OPENED]. Preparando cierre para aprobación."
  exit 1
fi

# FASE 1: Informe y confirmación
inform_situation
request_confirmation

# FASE 2: Verificar origen si se solicita
if [ "$ORIGIN_CHECK" = true ]; then
  check_origin
fi

# FASE 3: Emitir JSON 1 línea con la evidencia
if [ "$SINGLE_NORM" = true ]; then
  # Modo norma única - informar que se usa norma única en lugar de regla de 3 archivos
  echo "ℹ️  Norma única activada: session-start emite JSON 1 línea (rol, sprint, régimen, siguiente tarea, regla de despacho)."
  echo "❌  La regla de 3 archivos (orchestrator playbooks) no se aplica; la norma única sustituye."
fi

# Emitir JSON final
RESULT=$(emit_json "$DECLARED_ROLE" "$DECLARED_SPRINT" "$DECLARED_REGIMEN" "$DECLARED_SIGUIENTE_TAREFA" "$DECLARED_REGLA_DESPACHO")
echo "$RESULT"

# Crear lock file para indicar sesión activa
mkdir -p ".agents/context"
echo "{\"task\":\"T-298\",\"sprint\":\"$DECLARED_SPRINT\",\"branch\":\"$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'main')\",\"worktree\":\"$(pwd -P)\",\"opened\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"status\":\"open\",\"authorized_files\":[],\"regimen\":\"$DECLARED_REGIMEN\",\"regla_despacho\":\"$DECLARED_REGLA_DESPACHO\"}" > "$LOCK_FILE"

exit 0