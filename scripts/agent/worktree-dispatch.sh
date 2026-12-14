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

TASK_ID=""
PROFILE="coder"
BASE=""
BRANCH=""
WORKTREE_PATH=""
REGISTRY="${WORKTREE_REGISTRY:-$ROOT_DIR/.agents/context/dispatched.jsonl}"
MAX_CONCURRENCY="${WORKTREE_MAX_CONCURRENCY:-2}"
FORCE=false
FORCE_ADHOC=false
JSON_MODE=false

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
  --force                 Limpia y recrea el worktree si ya existe.
  --force-adhoc           Omita la guardia de sprint activo y fuerce el despacho.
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
      shift 2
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

if [ "$SPRINT_GUARDAR" = false ] && [ -n "$ACTIVE_SPRINT" ]; then
  # Guardia fail-closed: la tarea no está en el sprint activo
  if [ "$FORCE_ADHOC" = true ]; then
    log "⚠️  ADVERTENCIA: Tarea $TASK_ID no está en el sprint activo '$ACTIVE_SPRINT'. Se sobrepasa la guardia con --force-adhoc."
  else
    if [ "$JSON_MODE" = true ]; then
      export SPRINT_TASK_ID="$TASK_ID"
      python3 -c "
import json, os
task_id = os.environ.get('SPRINT_TASK_ID', 'desconocido')
print(json.dumps({'error': 'Tarea ' + task_id + ' no está en el sprint activo', 'status': 'ERROR', 'exit_code': 1}))
" && exit 1
    else
      echo "❌ ERROR: La tarea $TASK_ID no forma parte del sprint activo '$ACTIVE_SPRINT.'" >&2
      echo "" >&2
      echo "   Opciones:" >&2
      echo "   1. Encajar la tarea en una T-XXX abierta existente" >&2
      echo "   2. Añadir la tarea al sprint con aprobación del operador e instanciar task-XXX.md" >&2
      echo "   3. Diferir el despacho a docs/idea-inbox/" >&2
      exit 1
    fi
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

log() {
  if [ "$JSON_MODE" = false ]; then
    echo -e "$@"
  else
    echo -e "$@" >&2
  fi
}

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
  SPRINT_BASE_NAME="$(basename "$ACTIVE_SPRINT" .md)"
  RESEARCH_REL="docs/sprints/${SPRINT_BASE_NAME}-research.md"
  TASK_REL=".agents/tasks/task-${TASK_ID}.md"
  git cat-file -e "$BASE:$TASK_REL" 2>/dev/null || TASK_REL=".agents/tasks/task-${TASK_ID#T-}.md"
  for REQUIRED in "$TASK_REL" "$RESEARCH_REL"; do
    if ! git cat-file -e "$BASE:$REQUIRED" 2>/dev/null; then
      if [ "$JSON_MODE" = true ]; then
        python3 -c "import json,sys; print(json.dumps({'task_id':sys.argv[1],'status':'ERROR','error':'Plan no presente en la base: falta '+sys.argv[2]+' en '+sys.argv[3],'exit_code':1}))" "$TASK_ID" "$REQUIRED" "$BASE"
      else
        log "❌ ERROR: el plan no está en la rama base: falta $REQUIRED en $BASE."
        log "   Materializa y mergea la planificación antes de despachar workers,"
        log "   o usa --force-adhoc asumiendo el riesgo explícitamente."
      fi
      exit 1
    fi
  done
  # Dependencias declaradas en el task file de la base: deben estar ✅ en el sprint
  DEPS="$(git show "$BASE:$TASK_REL" 2>/dev/null | grep -iE '^- \*\*Dependencias\*\*:' | grep -oE 'T-[0-9]+' | sort -u || true)"
  for DEP in $DEPS; do
    if [ "$DEP" = "$TASK_ID" ]; then continue; fi
    if ! grep -qE "^\|[[:space:]]*(\*\*)?${DEP}(\*\*)?[[:space:]].*✅" "$ACTIVE_SPRINT" 2>/dev/null; then
      if [ "$JSON_MODE" = true ]; then
        python3 -c "import json,sys; print(json.dumps({'task_id':sys.argv[1],'status':'ERROR','error':'Dependencia no cerrada: '+sys.argv[2],'exit_code':1}))" "$TASK_ID" "$DEP"
      else
        log "❌ ERROR: dependencia $DEP de $TASK_ID no está cerrada (✅) en $ACTIVE_SPRINT. Despacho abortado."
      fi
      exit 1
    fi
  done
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
      python3 -c "import json, sys; print(json.dumps({'task_id': sys.argv[1], 'status': 'CONCURRENCY_LIMIT_REACHED', 'error': 'Límite de concurrencia alcanzado', 'active_worktrees': int(sys.argv[2]), 'max_concurrency': int(sys.argv[3]), 'exit_code': 1}))" "$TASK_ID" "$ACTIVE_WT_COUNT" "$MAX_CONCURRENCY"
    else
      log "❌ ERROR: Límite de concurrencia alcanzado ($ACTIVE_WT_COUNT worktrees activos, máximo: $MAX_CONCURRENCY)."
      log "   Política: C=2 (T-240/T-243). Espera a que finalice un carril e intégralo con worktree-merge.sh."
    fi
    exit 1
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
    log "⚠️  El worktree '$WORKTREE_PATH' ya existe. Recreando debido a flag --force..."
    git worktree remove --force "$WORKTREE_PATH" 2>/dev/null || true
    rm -rf "$WORKTREE_PATH" 2>/dev/null || true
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
  python3 -c "
import json, sys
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
