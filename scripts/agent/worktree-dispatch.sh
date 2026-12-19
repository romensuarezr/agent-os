#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/worktree-dispatch.sh — Aprovisionamiento de Git Worktrees efímeros
# ==============================================================================
# Aprovisiona un entorno aislado HERMANO al repo (<padre>/<repo>-<task-id>/),
# fuera del árbol (T-107: un worktree dentro del repo contamina el árbol y es
# la clase de accidente que originó T-103), con rama feat/<task-id>-<profile>,
# inyectando variables de entorno y contexto operativo.
#
# Salida JSON compatible con orquestadores:
#   {"task_id": "...", "profile": "...", "branch": "...", "base_ref": "...", "worktree_path": "...", "agent_os_root": "...", "status": "CREATED", "exit_code": 0}
# ==============================================================================

set -uo pipefail

# Pre-flight: verificación determinista de dependencias
for cmd in git python3 mkdir cat chmod grep df; do
  if ! command -v "$cmd" &>/dev/null; then
    echo "❌ ERROR: Dependencia requerida no encontrada: $cmd" >&2
    echo "Guía: Instala $cmd en tu sistema antes de continuar." >&2
    exit 1
  fi
done

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT_DIR" || exit 1

# log() debe definirse antes de cualquier uso (guardias de sprint/auto-tracking
# lo invocan antes de la configuración de rama/ruta). JSON_MODE llega por flag.
log() {
  if [ "${JSON_MODE:-false}" = false ]; then
    echo -e "$@"
  else
    echo -e "$@" >&2
  fi
}

TASK_ID=""
PROFILE="coder"
BASE=""
BASE_EXPLICIT=false
BRANCH=""
WORKTREE_PATH=""
REGISTRY="${WORKTREE_REGISTRY:-$ROOT_DIR/.agents/context/dispatched.jsonl}"
MAX_CONCURRENCY="${WORKTREE_MAX_CONCURRENCY:-2}"
FORCE=false
FORCE_ADHOC=false
REASON=""
REASON_SET=false
REASON_TRIMMED=""
BYPASS_ID_ACTUAL=""
JSON_MODE=false
SCRIPT_DIR_WD="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P || echo "$ROOT_DIR/scripts/agent")"

trim_ws() {
  local _s="${1:-}"
  _s="${_s#"${_s%%[![:space:]]*}"}"
  _s="${_s%"${_s##*[![:space:]]}"}"
  printf '%s' "$_s"
}

# Asienta el bypass --force-adhoc en el ledger vía lib/log-bypass.sh (T-289).
# Fail-closed: si no se puede registrar, devuelve != 0 y el caller aborta.
ensure_force_adhoc_bypass() {
  if [ -n "$BYPASS_ID_ACTUAL" ]; then return 0; fi
  local _lib="$SCRIPT_DIR_WD/lib/log-bypass.sh"
  if [ ! -f "$_lib" ]; then
    log "❌ ERROR: no se encuentra $_lib; el bypass --force-adhoc no es registrable (fail-closed)."
    return 1
  fi
  # shellcheck source=lib/log-bypass.sh
  . "$_lib"
  local _op="${AGENT_OS_OPERATOR:-${OPERATOR:-}}"
  if [ -z "$_op" ]; then _op="$(git config user.name 2>/dev/null || true)"; fi
  [ -z "$_op" ] && _op="${USER:-unknown}"
  BYPASS_ID_ACTUAL="${TASK_ID}-force-adhoc-$(date -u +%Y%m%dT%H%M%SZ 2>/dev/null || date +%Y%m%dT%H%M%S)"
  if [ -z "${BYPASS_LEDGER_FILE:-}" ]; then
    export BYPASS_LEDGER_FILE="$ROOT_DIR/.agents/context/bypass-ledger.jsonl"
  fi
  local _out
  _out="$(log_bypass --id "$BYPASS_ID_ACTUAL" --task "$TASK_ID" --source force-adhoc \
    --reason "$REASON_TRIMMED" --description "worktree-dispatch --force-adhoc para $TASK_ID" \
    --operator "$_op" --commit "" --notes "profile=$PROFILE branch=${BRANCH:-feat/${TASK_ID}-${PROFILE}}")" || return 1
  [ -n "$_out" ] && BYPASS_ID_ACTUAL="$_out"
  log "📒 Bypass registrado: $BYPASS_ID_ACTUAL (force-adhoc, ver bypass-ledger.jsonl)"
  return 0
}

show_help() {
  cat << 'EOF'
Uso: scripts/agent/worktree-dispatch.sh [OPCIONES]

Opciones:
  --task-id <ID>          ID de la tarea (obligatorio, ej: T-055).
  --profile <PERFIL>      Perfil del agente asignado (coder, qa-judge, etc. Default: coder).
  --base <REF>            Rama o commit base (default: HEAD actual).
  --branch <RAMA>         Nombre de la rama aislada (default: feat/<task-id>-<profile>).
  --path <DIR>            Ruta del worktree (default: <padre>/<repo>-<task-id>/,
                            hermano al repo, fuera del árbol).
  --registry <PATH>       Ruta del registro de despachos (default: .agents/context/dispatched.jsonl).
  --max-concurrency <N>   Límite de concurrencia de worktrees activos (default: 2 o WORKTREE_MAX_CONCURRENCY).
  --force                 Limpia y recrea el worktree si ya existe (rm -rf acotado a .worktrees/).
  --force-adhoc           Omita la guardia de sprint activo y fuerce el despacho.
  --reason <texto>        Motivo obligatorio (no vacío) del bypass --force-adhoc; se
                            asienta en bypass-ledger.jsonl vía lib/log-bypass.sh. Sin
                            --force-adhoc con causa (sin sprint activo o tarea fuera
                            del sprint en un repo con gestión de sprints), el despacho
                            se rechaza fail-closed.
  --json                  Emite únicamente JSON plano a stdout.
  -h, --help              Muestra esta ayuda.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --task-id)
      TASK_ID="$2"
      shift 2
      ;;
    --profile)
      PROFILE="$2"
      shift 2
      ;;
    --base)
      BASE="$2"
      BASE_EXPLICIT=true
      shift 2
      ;;
    --base=*)
      BASE="${1#--base=}"
      BASE_EXPLICIT=true
      shift
      ;;
    --branch)
      BRANCH="$2"
      shift 2
      ;;
    --path)
      WORKTREE_PATH="$2"
      shift 2
      ;;
    --registry)
      REGISTRY="$2"
      shift 2
      ;;
    --max-concurrency)
      MAX_CONCURRENCY="$2"
      shift 2
      ;;
    --force)
      FORCE=true
      shift
      ;;
    --force-adhoc)
      FORCE_ADHOC=true
      shift
      ;;
    --reason)
      REASON_SET=true
      if [ $# -ge 2 ]; then REASON="$2"; shift 2; else REASON=""; shift; fi
      ;;
    --reason=*)
      REASON_SET=true
      REASON="${1#--reason=}"
      shift
      ;;
    --json)
      JSON_MODE=true
      shift
      ;;
    -h|--help)
      show_help
      exit 0
      ;;
    *)
      if [ -z "$TASK_ID" ]; then
        TASK_ID="$1"
        shift
      else
        shift
      fi
      ;;
  esac
done

if [ -z "$TASK_ID" ]; then
  if [ "$JSON_MODE" = true ]; then
    python3 -c "import json; print(json.dumps({'error': 'Falta el argumento requerido --task-id', 'status': 'ERROR', 'exit_code': 1}))"
  else
    echo "❌ ERROR: Debes proporcionar un --task-id (ej: T-055)."
  fi
  exit 1
fi

# ------------------------------------------------------------------------------
# NEW: Guardia de sprint activo (T-XXX: flujo de ciclo de vida de tareas)
# ------------------------------------------------------------------------------
# Comprobar si existe un sprint-*.md activo en $ROOT_DIR/docs/sprints/ (excluyendo research y _archived)
ACTIVE_SPRINT=""
if [ -d "$ROOT_DIR/docs/sprints" ]; then
  ACTIVE_SPRINT=$(find "$ROOT_DIR/docs/sprints" -maxdepth 1 -name "sprint-[0-9][0-9]*.md" \
    | grep -v -E "research|_archived|report|trial|demo" | sort -V | tail -1 || true)
fi

# Verificar que el task file existe si hay un sprint activo
TASK_FILE_PATH=""
if [ -f "$ROOT_DIR/.agents/tasks/task-${TASK_ID}.md" ]; then
  TASK_FILE_PATH="$ROOT_DIR/.agents/tasks/task-${TASK_ID}.md"
elif [ -f "$ROOT_DIR/.agents/tasks/task-${TASK_ID#T-}.md" ]; then
  TASK_FILE_PATH="$ROOT_DIR/.agents/tasks/task-${TASK_ID#T-}.md"
fi

SPRINT_GUARDAR=false
if [ -n "$ACTIVE_SPRINT" ]; then
  # Verificar que TASK_ID aparece en la tabla del sprint activo
  if [ -f "$ACTIVE_SPRINT" ]; then
    if grep -qE "^\|[[:space:]]*${TASK_ID}[[:space:]]*\|" "$ACTIVE_SPRINT" 2>/dev/null || \
       grep -qE "^\|[[:space:]]*${TASK_ID}[[:space:]]" "$ACTIVE_SPRINT" 2>/dev/null; then
      SPRINT_GUARDAR=true
    fi
  fi
fi

# Guardia de sprint fail-closed (T-289): en un repo CON gestión de sprints
# (existe docs/sprints/), despachar sin sprint activo o con la tarea fuera
# del sprint activo se rechaza salvo bypass declarado --force-adhoc --reason
# con motivo no vacío, asentado en bypass-ledger.jsonl. Un repo sin
# docs/sprints/ (satélite bare / fixture histórico) conserva el comportamiento
# previo: la guardia no aplica. Cuando la tarea SÍ está en el sprint, el
# comportamiento se conserva intacto (si además se pasa --reason con
# --force-adhoc, el bypass también queda registrado).
REASON_TRIMMED="$(trim_ws "$REASON")"
SPRINT_MANAGED=false
[ -d "$ROOT_DIR/docs/sprints" ] && SPRINT_MANAGED=true
BYPASS_REQUIRED=false
if [ "$SPRINT_GUARDAR" = false ] && [ "$SPRINT_MANAGED" = true ]; then
  BYPASS_REQUIRED=true
fi

if [ "$BYPASS_REQUIRED" = true ]; then
  if [ "$FORCE_ADHOC" != true ]; then
    if [ "$JSON_MODE" = true ]; then
      export SPRINT_TASK_ID="$TASK_ID"
      python3 -c "
import json, os
task_id = os.environ.get('SPRINT_TASK_ID', 'desconocido')
print(json.dumps({'error': 'Tarea ' + task_id + ' sin sprint activo que la contenga (bypass requerido: --force-adhoc --reason <motivo>)', 'status': 'ERROR', 'exit_code': 1}))
" && exit 1
    else
      if [ -n "$ACTIVE_SPRINT" ]; then
        echo "❌ ERROR: La tarea $TASK_ID no forma parte del sprint activo '$ACTIVE_SPRINT'." >&2
      else
        echo "❌ ERROR: No hay sprint activo en docs/sprints/ para la tarea $TASK_ID." >&2
      fi
      echo "" >&2
      echo "   Opciones:" >&2
      echo "   1. Encajar la tarea en una T-XXX abierta existente" >&2
      echo "   2. Añadir la tarea al sprint con aprobación del operador e instanciar task-XXX.md" >&2
      echo "   3. Diferir el despacho a docs/idea-inbox/" >&2
      echo "   4. Bypass declarado: --force-adhoc --reason \"<motivo obligatorio>\" (queda en bypass-ledger.jsonl)" >&2
      exit 1
    fi
  fi
  # Hay --force-adhoc: el motivo es obligatorio y el bypass se registra.
  if [ -z "$REASON_TRIMMED" ]; then
    if [ "$JSON_MODE" = true ]; then
      python3 -c "
import json
print(json.dumps({'error': '--force-adhoc requiere --reason <motivo> no vacío (bypass registrado en bypass-ledger.jsonl)', 'status': 'ERROR', 'exit_code': 1}))
" && exit 1
    else
      echo "❌ ERROR: --force-adhoc requiere --reason <motivo> no vacío." >&2
      echo "   Sin motivo no hay bypass válido: indica la causa, p. ej.:" >&2
      echo "     bash scripts/agent/worktree-dispatch.sh --task-id $TASK_ID --force-adhoc --reason \"<motivo>\" --json" >&2
      exit 1
    fi
  fi
  if ! ensure_force_adhoc_bypass; then
    if [ "$JSON_MODE" = true ]; then
      python3 -c "
import json
print(json.dumps({'error': 'No se pudo asentar el bypass en bypass-ledger.jsonl (fail-closed, sin despacho)', 'status': 'ERROR', 'exit_code': 1}))
"
    else
      echo "❌ ERROR: No se pudo asentar el bypass en bypass-ledger.jsonl (fail-closed, sin despacho)." >&2
    fi
    exit 1
  fi
  log "⚠️  ADVERTENCIA: bypass --force-adhoc para $TASK_ID registrado ($BYPASS_ID_ACTUAL)."
elif [ "$FORCE_ADHOC" = true ] && [ "$REASON_SET" = true ]; then
  # La tarea está en el sprint (o repo sin gestión de sprints): se conserva el
  # comportamiento previo, pero un --reason explícito vacío es inválido y uno
  # válido asienta el bypass igualmente.
  if [ -z "$REASON_TRIMMED" ]; then
    echo "❌ ERROR: --reason vacío no es un motivo válido para --force-adhoc." >&2
    exit 1
  fi
  if ! ensure_force_adhoc_bypass; then
    echo "❌ ERROR: No se pudo asentar el bypass en bypass-ledger.jsonl (fail-closed, sin despacho)." >&2
    exit 1
  fi
fi

# Si hay sprint activo y la tarea está en él, verificar que existe el task file
if [ "$SPRINT_GUARDAR" = true ] && [ "$FORCE_ADHOC" = false ] && [ -n "$ACTIVE_SPRINT" ]; then
  if [ -z "$TASK_FILE_PATH" ]; then
    if [ "$JSON_MODE" = true ]; then
      python3 -c "
import json
print(json.dumps({'error': 'Tarea ' + '$TASK_ID' + ' está en el sprint activo pero falta task file .agents/tasks/task-XXX.md', 'status': 'ERROR', 'exit_code': 1}))
" && exit 1
    else
      log "❌ ERROR: La tarea $TASK_ID está en el sprint activo pero falta su task file .agents/tasks/task-XXX.md"
      log ""
      log "   Opciones:"
      log "   1. Encajar la tarea en una T-XXX abierta existente"
      log "   2. Añadir la tarea al sprint con aprobación del operador e instanciar task-XXX.md"
      log "   3. Diferir el despacho a docs/idea-inbox/"
      exit 1
    fi
  fi
fi

# T-298: caja validada contra el repo antes de despachar; hueco literal y parada.
if [ -n "$TASK_FILE_PATH" ] && [ -f "$ROOT_DIR/scripts/agent/validate-sprint-planning.sh" ]; then
  if ! bash "$ROOT_DIR/scripts/agent/validate-sprint-planning.sh" --box "$TASK_FILE_PATH" --root "$ROOT_DIR" >&2; then
    echo "❌ ERROR: caja de $TASK_ID inválida contra el repo; despacho detenido." >&2
    exit 28
  fi
fi

# Auto-tracking: si la tarea está ⬜ Pendiente en el sprint, cámbialo a 🔄 En ejecución
# Solo en el repo principal, nunca dentro del worktree paralelo
if [ "$SPRINT_GUARDAR" = true ] && [ "$FORCE_ADHOC" = false ] && [ -n "$ACTIVE_SPRINT" ] && [ -f "$ACTIVE_SPRINT" ]; then
  # Usar sed para actualizar solo la fila específica de la tarea
  # Patrón robusto: busca la línea con el TASK_ID y ⬜ Pendiente, y la reemplaza
  if grep -qE "^\|[[:space:]]*(\\*\\*)?${TASK_ID}(\\*\\*)?[[:space:]]*⬜[[:space:]]*Pendiente" "$ACTIVE_SPRINT" 2>/dev/null; then
    sed -i -E "s/(\\|[[:space:]]*(\\*\\*)?${TASK_ID}(\\*\\*)?[[:space:]]*)⬜[[:space:]]*Pendiente/\\1🔄 En ejecución/" "$ACTIVE_SPRINT" 2>/dev/null || true
    log "🔄 Auto-tracking: estado de $TASK_ID cambiado de ⬜ Pendiente a 🔄 En ejecución en $ACTIVE_SPRINT"
  elif grep -qE "^\|[[:space:]]*(\\*\\*)?${TASK_ID}(\\*\\*)?[[:space:]]*🔄[[:space:]]*En[[:space:]]*ejecución" "$ACTIVE_SPRINT" 2>/dev/null; then
    log "ℹ️  Tarea $TASK_ID ya está marcada como 🔄 En ejecución en $ACTIVE_SPRINT"
  fi
fi

# Configurar valores derivados por defecto
[ -z "$BRANCH" ] && BRANCH="feat/${TASK_ID}-${PROFILE}"
# Canónico T-107: hermano al checkout, fuera del árbol. Expansión pura de bash
# (sin dirname/basename) para no añadir dependencias al pre-flight.
[ -z "$WORKTREE_PATH" ] && WORKTREE_PATH="${ROOT_DIR%/*}/${ROOT_DIR##*/}-${TASK_ID}"
# ------------------------------------------------------------------------------
# Base resolution: use origin/main when available, fallback to local main or HEAD
# ------------------------------------------------------------------------------
# Si --base se pasó explícitamente, se usa tal como está.
if [ -z "$BASE" ]; then
  # Verificar si existe remoto origin
  if git remote get-url origin >/dev/null 2>&1; then
    # Fetch origin main para asegurar que origin/main está actualizado
    git fetch origin main --quiet 2>/dev/null || true
    # Si existe origin/main, usarlo como base
    if git rev-parse --verify origin/main >/dev/null 2>&1; then
      BASE="origin/main"
    else
      # Fallback a main local si existe, o HEAD actual
      if git rev-parse --verify main >/dev/null 2>&1; then
        BASE="main"
      else
        BASE="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'HEAD')"
      fi
    fi
  else
    # Sin remoto origin (repos locales / fixtures de tests): fallback a main o HEAD
    if git rev-parse --verify main >/dev/null 2>&1; then
      BASE="main"
    else
      BASE="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'HEAD')"
    fi
  fi
fi

# Base explícita: debe ser ancestro de origin/main (o de main sin remoto) (T-289).
# El default (sin --base) no se toca: sigue resolviendo a origin/main arriba.
# Fail-closed: base no resoluble o no ancestro => rechazo sin despacho.
if [ "$BASE_EXPLICIT" = true ]; then
  BASE_TARGET=""
  if git rev-parse --verify "origin/main^{commit}" >/dev/null 2>&1; then
    BASE_TARGET="origin/main"
  elif git rev-parse --verify "main^{commit}" >/dev/null 2>&1; then
    BASE_TARGET="main"
  fi
  BASE_COMMIT="$(git rev-parse --verify "${BASE}^{commit}" 2>/dev/null || true)"
  if [ -z "$BASE_TARGET" ] || [ -z "$BASE_COMMIT" ] || ! git merge-base --is-ancestor "$BASE_COMMIT" "$BASE_TARGET" 2>/dev/null; then
    if [ "$JSON_MODE" = true ]; then
      BASE_ERR_TARGET="${BASE_TARGET:-<sin destino>}"; BASE_ERR_VALUE="$BASE" python3 -c "
import json, os
print(json.dumps({'error': 'Base explícita ' + os.environ.get('BASE_ERR_VALUE','') + ' no es ancestro verificable de ' + os.environ.get('BASE_ERR_TARGET',''), 'status': 'ERROR', 'exit_code': 1}))
"
    else
      log "❌ ERROR: la base explícita '$BASE' no es ancestro de '${BASE_TARGET:-origin/main|main}' (fail-closed)."
      log "   Los worktrees nacen de la línea principal: pasa una base ancestro de origin/main (o de main) o no pases --base."
    fi
    exit 1
  fi
fi

# ADVERTENCIA: Si estamos en una rama feat/* y origin/main existe (y no se pasó --base ni --force-adhoc),
# avisar pero seguir creando el worktree desde origin/main (no desde la feat/* vieja!)
CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'unknown')"
HAS_ORIGIN_MAIN=false
if git rev-parse --verify origin/main >/dev/null 2>&1; then
  HAS_ORIGIN_MAIN=true
  # Contar commits que HEAD está detrás de origin/main
  BEHIND_COUNT="$(git rev-list --count HEAD..origin/main 2>/dev/null || echo 0)"
else
  BEHIND_COUNT=0
fi

if [ "$HAS_ORIGIN_MAIN" = true ] && [ -n "$BASE" ] && [ "$BASE" != "origin/main" ] && [ "$FORCE_ADHOC" != "true" ]; then
  # Verificar si estamos en una rama feat/* o HEAD está detrás de origin/main
  IS_FEAT_BRANCH=false
  case "$CURRENT_BRANCH" in
    feat/*) IS_FEAT_BRANCH=true ;;
  esac
  if [ "$IS_FEAT_BRANCH" = true ] || [ "$BEHIND_COUNT" -gt 0 ]; then
    if [ "$JSON_MODE" = true ]; then
      echo "⚠️  ADVERTENCIA: Rama actual '$CURRENT_BRANCH' ($BEHIND_COUNT commits detrás de origin/main). El repo principal debe mantenerse en main actualizado; los worktrees nuevos nacen de origin/main." >&2
    else
      echo "⚠️  Rama actual '$CURRENT_BRANCH' ($BEHIND_COUNT commits detrás de origin/main). El repo principal debe mantenerse en main actualizado; los worktrees nuevos nacen de origin/main." >&2
    fi
  fi
fi

log "🚀 [worktree-dispatch] Preparando worktree para '$TASK_ID'..."
log "   Perfil:        $PROFILE"
log "   Rama:          $BRANCH"
log "   Base:          $BASE"
log "   Ruta:          $WORKTREE_PATH"


# ------------------------------------------------------------------------------
# Gate plan-en-base + dependencias (incidente sprint 43 satélite, 2026-12-14):
# no se despacha un worker si el plan (task file + research del sprint) no
# está ya en el commit base, ni si una dependencia declarada no está cerrada.
# La secuencia no se confía: se verifica el estado. --force-adhoc lo salta
# con aviso, como el resto de guardias de sprint.
# ------------------------------------------------------------------------------
if [ "$SPRINT_GUARDAR" = true ] && [ "$FORCE_ADHOC" = false ] && [ -n "$ACTIVE_SPRINT" ]; then
  # Fuente única (T-281): lib/plan-gate.sh lee sprint/task/research de la BASE,
  # nunca del working tree. PLAN_GATE_JSON conserva el contrato JSON previo.
  # shellcheck source=lib/plan-gate.sh
  . "$ROOT_DIR/scripts/agent/lib/plan-gate.sh"
  PLAN_GATE_JSON="$JSON_MODE"
  SPRINT_REL="docs/sprints/$(basename "$ACTIVE_SPRINT")"
  if ! plan_gate_check "$TASK_ID" "$BASE" "$SPRINT_REL"; then
    exit 1
  fi
fi

# ------------------------------------------------------------------------------
# 0. Gate de disco (T-107, ADR 004): sin espacio no se despacha
# ------------------------------------------------------------------------------
# Se mide en el ancestro existente más cercano a la ruta destino (así cubre el
# default hermano-fuera-del-árbol y cualquier --path). Fail-closed: si no se
# puede medir, se rehúsa con mensaje accionable, nunca se adivina.
MIN_FREE_GB="${WORKTREE_MIN_FREE_GB:-5}"
if [[ ! "$MIN_FREE_GB" =~ ^[0-9]+$ ]]; then
  log "❌ ERROR: WORKTREE_MIN_FREE_GB inválido: '$MIN_FREE_GB' (entero en GB)."
  exit 1
fi
WT_PROBE="$WORKTREE_PATH"
while [ ! -d "$WT_PROBE" ] && [ "$WT_PROBE" != "/" ] && [ -n "$WT_PROBE" ]; do
  WT_PROBE="${WT_PROBE%/*}"
done
FREE_KB="$(df -k "$WT_PROBE" 2>/dev/null | python3 -c "import sys; print(sys.stdin.read().splitlines()[-1].split()[3])" 2>/dev/null || echo 0)"
if [[ ! "$FREE_KB" =~ ^[0-9]+$ ]]; then FREE_KB=0; fi
if [ "$FREE_KB" -lt $((MIN_FREE_GB * 1024 * 1024)) ]; then
  FREE_GB_MSG="$(python3 -c "print(round($FREE_KB/1024/1024,1))" 2>/dev/null || echo '?')"
  if [ "$JSON_MODE" = true ]; then
    python3 -c "import json,sys; print(json.dumps({'task_id':sys.argv[1],'status':'ERROR','error':'Disco insuficiente','exit_code':1}))" "$TASK_ID"
  else
    log "❌ ERROR: disco insuficiente para despachar (libres: ${FREE_GB_MSG} GB, mínimo: ${MIN_FREE_GB} GB)."
    log "   Política: ADR 004. Libera espacio o ajusta WORKTREE_MIN_FREE_GB."
  fi
  exit 1
fi

# ------------------------------------------------------------------------------
# 0b. Gate de concurrencia controlada (T-240, T-243): límite C=2
# ------------------------------------------------------------------------------
if [[ "$MAX_CONCURRENCY" =~ ^[0-9]+$ ]] && [ "$MAX_CONCURRENCY" -gt 0 ]; then
  git worktree prune 2>/dev/null || true
  ACTIVE_WT_COUNT="$(git worktree list --porcelain 2>/dev/null | grep '^worktree ' | grep -v "^worktree $(pwd -P)$" | grep -v "^worktree $ROOT_DIR$" | wc -l || echo 0)"
  
  RESOLVED_CURRENT="$( (cd "$WORKTREE_PATH" 2>/dev/null && pwd -P) || echo "$WORKTREE_PATH" )"
  IS_CURRENT_EXISTING=false
  if [ -d "$WORKTREE_PATH" ] || (git worktree list --porcelain 2>/dev/null | grep -q "worktree $RESOLVED_CURRENT"); then
    IS_CURRENT_EXISTING=true
  fi

  if [ "$IS_CURRENT_EXISTING" = false ] && [ "$ACTIVE_WT_COUNT" -ge "$MAX_CONCURRENCY" ]; then
    if [ "$JSON_MODE" = true ]; then
      python3 -c "import json, sys; print(json.dumps({'task_id': sys.argv[1], 'status': 'CONCURRENCY_LIMIT_REACHED', 'error': 'Límite de concurrencia alcanzado: parada y escalada al operador; sin subagente nativo ni implementación del coordinador', 'active_worktrees': int(sys.argv[2]), 'max_concurrency': int(sys.argv[3]), 'exit_code': 29}))" "$TASK_ID" "$ACTIVE_WT_COUNT" "$MAX_CONCURRENCY"
    else
      log "❌ ERROR: Límite de concurrencia alcanzado ($ACTIVE_WT_COUNT worktrees activos, máximo: $MAX_CONCURRENCY)."
      log "   Política: C=2 (T-240/T-243). Parada y escalada al operador: sin subagente nativo ni implementación del coordinador. Espera a que finalice un carril e intégralo con worktree-merge.sh."
    fi
    exit 29
  fi
fi

# ------------------------------------------------------------------------------
# 1. Comprobación preventiva de inconsistencias (git worktree prune)
# ------------------------------------------------------------------------------
log "🧹 [1/4] Ejecutando saneamiento preventivo (git worktree prune)..."
git worktree prune 2>/dev/null || true

# Comprobar si ya existe la ruta en disco o en los metadatos de git
EXISTING_WORKTREES=$(git worktree list --porcelain 2>/dev/null || true)
WORKTREE_ALREADY_EXISTS=false

RESOLVED_WT="$( (cd "$WORKTREE_PATH" 2>/dev/null && pwd -P) || echo "$WORKTREE_PATH" )"
if [ -d "$WORKTREE_PATH" ] || echo "$EXISTING_WORKTREES" | grep -q "worktree $RESOLVED_WT"; then
  WORKTREE_ALREADY_EXISTS=true
fi

if [ "$WORKTREE_ALREADY_EXISTS" = true ]; then
  if [ "$FORCE" = true ]; then
    # rm -rf acotado (T-289): solo rutas resueltas estrictamente bajo el
    # directorio canónico de worktrees del repo (.worktrees/, worktrees/) o
    # bajo el patrón canónico hermano (<padre>/<repo>-<task>). Cualquier otra
    # ruta (/, home, el propio repo, rutas con ..) se rechaza sin borrar.
    RESOLVED_RM="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$WORKTREE_PATH")"
    ROOT_REAL="$(cd "$ROOT_DIR" 2>/dev/null && pwd -P || echo "$ROOT_DIR")"
    PARENT_REAL="${ROOT_REAL%/*}"
    REPO_BASENAME="${ROOT_REAL##*/}"
    RM_ALLOWED=false
    case "$RESOLVED_RM" in
      "$ROOT_REAL/.worktrees/"*) RM_ALLOWED=true ;;
      "$ROOT_REAL/worktrees/"*) RM_ALLOWED=true ;;
      "$PARENT_REAL/$REPO_BASENAME-"*)
        [ "${#RESOLVED_RM}" -gt $(( ${#PARENT_REAL} + 1 + ${#REPO_BASENAME} + 1 )) ] && RM_ALLOWED=true
        ;;
    esac
    if [ "$RM_ALLOWED" != true ]; then
      if [ "$JSON_MODE" = true ]; then
        RM_ERR_PATH="$RESOLVED_RM" python3 -c "
import json, os
print(json.dumps({'error': 'rm -rf rechazado: ' + os.environ.get('RM_ERR_PATH','') + ' no está bajo .worktrees/ ni bajo el patrón canónico hermano', 'status': 'ERROR', 'exit_code': 1}))
"
      else
        log "❌ ERROR: rm -rf rechazado: '$RESOLVED_RM' no está estrictamente bajo .worktrees/ (ni bajo el patrón canónico hermano <repo>-<task>)."
        log "   Nada ha sido borrado. Usa una ruta de worktree canónica o elimina a mano."
      fi
      exit 1
    fi
    log "⚠️  El worktree '$WORKTREE_PATH' ya existe. Recreando debido a flag --force..."
    git worktree remove --force "$WORKTREE_PATH" 2>/dev/null || true
    rm -rf "$RESOLVED_RM" 2>/dev/null || true
    git worktree prune 2>/dev/null || true
  else
    log "❌ ERROR: El worktree '$WORKTREE_PATH' ya existe."
    log "   Usa --force para recrearlo o elimina el anterior con: git worktree remove --force $WORKTREE_PATH"
    if [ "$JSON_MODE" = true ]; then
      python3 -c "
import json, sys
data = {
    'task_id': sys.argv[1],
    'status': 'EXISTS',
    'worktree_path': sys.argv[2],
    'branch': sys.argv[3],
    'error': 'Worktree already exists',
    'exit_code': 1
}
print(json.dumps(data))
" "$TASK_ID" "$WORKTREE_PATH" "$BRANCH"
    fi
    exit 1
  fi
fi

# Comprobar si la rama ya existe
if git rev-parse --verify "refs/heads/$BRANCH" >/dev/null 2>&1; then
  if [ "$FORCE" = true ]; then
    log "⚠️  La rama '$BRANCH' ya existe. Eliminándola debido a flag --force..."
    # stdout también se suprime: `branch -D` confirma en stdout y rompería
    # el contrato JSON en modo --json (T-104).
    git branch -D "$BRANCH" >/dev/null 2>&1 || true
  else
    log "ℹ️  La rama '$BRANCH' ya existe. Reutilizando rama..."
  fi
fi

# ------------------------------------------------------------------------------
# 2. Creación del Worktree Efímero
# ------------------------------------------------------------------------------
log "📦 [2/4] Creando worktree en $WORKTREE_PATH..."
mkdir -p "$(dirname "$WORKTREE_PATH")"

if git rev-parse --verify "refs/heads/$BRANCH" >/dev/null 2>&1; then
  # Reutilizar rama existente
  git worktree add "$WORKTREE_PATH" "$BRANCH" >/dev/null
else
  # Crear nueva rama derivada de BASE
  git worktree add -b "$BRANCH" "$WORKTREE_PATH" "$BASE" >/dev/null
fi

if [ ! -d "$WORKTREE_PATH" ]; then
  log "❌ ERROR: Falló la creación del worktree en $WORKTREE_PATH."
  exit 1
fi

# ------------------------------------------------------------------------------
# 3. Inyección de Contexto y Variables de Entorno (AGENT_OS_ROOT)
# ------------------------------------------------------------------------------
log "💉 [3/4] Inyectando contexto operativo y AGENT_OS_ROOT..."
AGENT_OS_ROOT="$(git rev-parse --show-toplevel)"
REAL_WORKTREE_PATH="$(cd "$WORKTREE_PATH" && pwd -P)"

# Inyectar archivo de contexto local en el worktree
mkdir -p "$WORKTREE_PATH/.agents/context"
cat << EOF > "$WORKTREE_PATH/.agents/context/worktree.env"
# ==============================================================================
# Inyección de contexto para Worktree Efímero (agent-os)
# ==============================================================================
export AGENT_OS_ROOT="$AGENT_OS_ROOT"
export AGENT_OS_TASK_ID="$TASK_ID"
export AGENT_OS_PROFILE="$PROFILE"
export AGENT_OS_WORKTREE_PATH="$REAL_WORKTREE_PATH"
export AGENT_OS_BASE_REF="$BASE"
export AGENT_OS_BRANCH="$BRANCH"
export AGENT_OS_DELIBERATION_FILE="$REAL_WORKTREE_PATH/.agents/context/deliberation-${TASK_ID}.json"
EOF

# Crear enlace o asegurar disponibilidad de perfiles y scripts si fuera necesario
chmod +x "$WORKTREE_PATH/.agents/context/worktree.env"

# ------------------------------------------------------------------------------
# 3b. Registro en dispatched.jsonl (Trazabilidad determinista)
# ------------------------------------------------------------------------------
mkdir -p "$(dirname "$REGISTRY")"
DISPATCH_TIMESTAMP="$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || date +"%Y-%m-%dT%H:%M:%SZ")"

python3 -c "
import json, sys
entry = {
    'task_id': sys.argv[1],
    'profile': sys.argv[2],
    'branch': sys.argv[3],
    'base_ref': sys.argv[4],
    'worktree_path': sys.argv[5],
    'agent_os_root': sys.argv[6],
    'status': 'CREATED',
    'deliberation': 'PENDING',
    'dispatched_at': sys.argv[7]
}
with open(sys.argv[8], 'a') as f:
    f.write(json.dumps(entry) + '\n')
" "$TASK_ID" "$PROFILE" "$BRANCH" "$BASE" "$REAL_WORKTREE_PATH" "$AGENT_OS_ROOT" "$DISPATCH_TIMESTAMP" "$REGISTRY" 2>/dev/null || true

# ------------------------------------------------------------------------------
# 4. Reporte de Éxito
# ------------------------------------------------------------------------------
log "✅ [4/4] Worktree aprovisionado satisfactoriamente."

if [ "$JSON_MODE" = true ]; then
  WD_BYPASS_ID="$BYPASS_ID_ACTUAL" WD_REASON="$REASON_TRIMMED" python3 -c "
import json, os, sys
data = {
    'task_id': sys.argv[1],
    'profile': sys.argv[2],
    'branch': sys.argv[3],
    'base_ref': sys.argv[4],
    'worktree_path': sys.argv[5],
    'agent_os_root': sys.argv[6],
    'deliberation': 'PENDING',
    'status': 'CREATED',
    'exit_code': 0
}
if os.environ.get('WD_BYPASS_ID'):
    data['bypass_id'] = os.environ['WD_BYPASS_ID']
    data['reason'] = os.environ.get('WD_REASON', '')
print(json.dumps(data))
" "$TASK_ID" "$PROFILE" "$BRANCH" "$BASE" "$REAL_WORKTREE_PATH" "$AGENT_OS_ROOT"
else
  echo ""
  echo "======================================================"
  echo "  🌿 WORKTREE APROVISIONADO EXITOSAMENTE"
  echo "======================================================"
  echo "  Task ID:         $TASK_ID"
  echo "  Perfil:          $PROFILE"
  echo "  Rama asignada:   $BRANCH"
  echo "  Base ref:        $BASE"
  echo "  Ruta Worktree:   $REAL_WORKTREE_PATH"
  echo "  AGENT_OS_ROOT:   $AGENT_OS_ROOT"
  echo "  Deliberación:    PENDING ($REAL_WORKTREE_PATH/.agents/context/deliberation-${TASK_ID}.json)"
  echo "======================================================"
  echo "  Para entrar al worktree y deliberar:"
  echo "    cd $WORKTREE_PATH && source .agents/context/worktree.env"
  echo "    bash \$AGENT_OS_ROOT/scripts/agent/deliberate-plan.sh --task-id $TASK_ID --plan .agents/context/plan-draft.md"
  echo "======================================================"
fi

exit 0
