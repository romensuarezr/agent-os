#!/usr/bin/env bash
# check-session.sh — Detecta si hay una sesión de Antigravity abierta.
# Uso: bash scripts/agent/check-session.sh
# Salida:
#   exit 0 + "NO_ACTIVE_SESSION" → no hay sesión abierta, seguro proceder
#   exit 1 + JSON del lock       → hay sesión sin cerrar, activar Modo Rescate
#   exit 0 + "WARNING: ..."      → no hay lock pero hay cambios en src/ sin commitear
# ==============================================================================
# COMPROBACIÓN DE ACTUALIZACIONES DEL CORE
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
NON_INTERACTIVE=false
FETCH_ORIGIN=false
for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "check-session.sh" \
      "bash scripts/agent/check-session.sh [--non-interactive]" \
      "Detecta si existe una sesión de desarrollo activa, verifica el lock .agent-session.lock y el estado del árbol de trabajo." \
      "--non-interactive       Omite prompts interactivos y reporta CORE_UPDATE_AVAILABLE sin bloquearse" \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/check-session.sh"
  elif [ "$arg" = "--non-interactive" ] || [ "$arg" = "--batch" ]; then
    NON_INTERACTIVE=true
  elif [ "$arg" = "--fetch" ]; then
    FETCH_ORIGIN=true
  fi
done

# Pre-flight de dependencias básicas
for cmd in git bash sed awk date; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "❌ ERROR: Dependencia requerida no encontrada: $cmd" >&2
    exit 1
  fi
done
if [ -f "$SCRIPT_DIR/lib/date-utils.sh" ]; then
  source "$SCRIPT_DIR/lib/date-utils.sh"
fi
if [ -f "$SCRIPT_DIR/lib/portable-timeout.sh" ]; then
  source "$SCRIPT_DIR/lib/portable-timeout.sh"
fi

DEFAULT_CORE="$(cd "$SCRIPT_DIR/../.." && pwd)"
AGENT_OS_CORE_DIR="${AGENT_OS_PATH:-}"
if [ -z "$AGENT_OS_CORE_DIR" ]; then
  if [ -d "$DEFAULT_CORE/.git" ] && git -C "$DEFAULT_CORE" remote -v 2>/dev/null | grep -q "agent-os"; then
    AGENT_OS_CORE_DIR="$DEFAULT_CORE"
  fi
fi
# §4 bidireccional: core local accesible junto al satélite (../agent-os) como
# fuente adicional de VERSION/SHA cuando no hay AGENT_OS_PATH ni clone local.
if [ -z "$AGENT_OS_CORE_DIR" ] && [ -f "../agent-os/VERSION" ]; then
  AGENT_OS_CORE_DIR="$(cd ../agent-os 2>/dev/null && pwd || echo "../agent-os")"
fi

# Omitir si estamos dentro del propio repositorio core de agent-os (incluso en worktrees)
CURRENT_REPO_RAW=$(git rev-parse --show-toplevel 2>/dev/null || echo "")
CURRENT_REPO_NAME=""
[ -n "$CURRENT_REPO_RAW" ] && CURRENT_REPO_NAME=$(basename "$CURRENT_REPO_RAW" 2>/dev/null || echo "")

REAL_CURRENT=$(pwd -P)
REAL_CORE=""
if [ -n "$AGENT_OS_CORE_DIR" ]; then
  REAL_CORE=$( (cd "$AGENT_OS_CORE_DIR" 2>/dev/null && pwd -P) || echo "$AGENT_OS_CORE_DIR" )
fi

GIT_COMMON_RAW=$(git rev-parse --git-common-dir 2>/dev/null || echo "")
GIT_COMMON_DIR=""
if [ -n "$GIT_COMMON_RAW" ]; then
  GIT_COMMON_DIR=$( (cd "$GIT_COMMON_RAW" 2>/dev/null && pwd -P) || echo "$GIT_COMMON_RAW" )
fi

ORIGIN_URL=$(git config --get remote.origin.url 2>/dev/null || git remote get-url origin 2>/dev/null || echo "")

# §5: Check de origin (T-298): línea determinista consumible por
# session-start y sprint-planning, que ya ejecutan este script.
# Sin red salvo --fetch explícito.
if [ "$FETCH_ORIGIN" = true ]; then git fetch --quiet origin 2>/dev/null || true; fi
CURRENT_BRANCH_SESSION="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo '')"
ORIGIN_REF="origin/$CURRENT_BRANCH_SESSION"
git rev-parse --verify --quiet "$ORIGIN_REF" >/dev/null 2>&1 || ORIGIN_REF="origin/main"
if git rev-parse --verify --quiet "$ORIGIN_REF" >/dev/null 2>&1; then
  read -r AHEAD_COUNT BEHIND_COUNT <<EOF_COUNTS
$(git rev-list --left-right --count "HEAD...$ORIGIN_REF" 2>/dev/null || echo "0 0")
EOF_COUNTS
  echo "ORIGIN_STATUS rama=$CURRENT_BRANCH_SESSION ref=$ORIGIN_REF detras=$BEHIND_COUNT delante=$AHEAD_COUNT"
  if [ "$BEHIND_COUNT" -gt 0 ]; then
    echo "⚠️  Rama actual '$CURRENT_BRANCH_SESSION' ($BEHIND_COUNT commits detrás de $ORIGIN_REF). Actualiza antes de trabajar; los worktrees nuevos nacen de origin/main."
  fi
else
  echo "ORIGIN_STATUS rama=$CURRENT_BRANCH_SESSION ref=ninguna detras=desconocido delante=desconocido"
fi

if [ "$CURRENT_REPO_NAME" = "agent-os" ] || \
   { [ -n "$REAL_CORE" ] && [ "$REAL_CURRENT" = "$REAL_CORE" ]; } || \
   [[ "$GIT_COMMON_DIR" == *"agent-os/.git"* ]] || \
   [[ "$ORIGIN_URL" =~ romensuarezr/agent-os(\.git)?$ ]] || \
   [[ "$ORIGIN_URL" =~ /agent-os(\.git)?$ ]]; then
  is_core=true
else
  is_core=false
fi

if [ "$is_core" = "false" ]; then
  LAST_SYNC_FILE=".agents/context/last-sync.md"
  CHANGELOG_FILE=".agents/context/agent-os-changelog.md"
  
  # 1. Leer fecha de última sync (primer token de la primera línea para retrocompatibilidad)
  LAST_SYNC_DATE=""
  if [ -f "$LAST_SYNC_FILE" ]; then
    LAST_SYNC_DATE=$(head -n 1 "$LAST_SYNC_FILE" 2>/dev/null | sed 's/skipped: //g' | awk '{print $1}' || echo "")
  fi
  
  REQUIRES_CHECK_BY_TIME=false
  if [ -z "$LAST_SYNC_DATE" ]; then
    REQUIRES_CHECK_BY_TIME=true
  fi
  
  # Calcular días transcurridos si hay fecha
  if [ "$REQUIRES_CHECK_BY_TIME" = "false" ]; then
    LAST_SYNC_EPOCH=$(portable_epoch "$LAST_SYNC_DATE" 2>/dev/null || echo 0)
    CURRENT_EPOCH=$(date +%s)
    DIFF_SECONDS=$((CURRENT_EPOCH - LAST_SYNC_EPOCH))
    DIFF_DAYS=$((DIFF_SECONDS / 86400))
    if [ "$DIFF_DAYS" -ge 7 ]; then
      REQUIRES_CHECK_BY_TIME=true
    fi
  fi

  # 2. Obtener hash de commit local registrado
  LOCAL_COMMIT=""
  if [ -f "$LAST_SYNC_FILE" ]; then
    LOCAL_COMMIT=$(grep -E '^commit:' "$LAST_SYNC_FILE" 2>/dev/null | awk '{print $2}' || echo "")
  fi
  if [ -z "$LOCAL_COMMIT" ] && [ -f "$CHANGELOG_FILE" ]; then
    LOCAL_COMMIT=$(head -n 1 "$CHANGELOG_FILE" 2>/dev/null | grep -E -o '[0-9a-f]{40}' || echo "")
  fi
  if [ -z "$LOCAL_COMMIT" ] && [ -n "$AGENT_OS_CORE_DIR" ] && [ -d "$AGENT_OS_CORE_DIR/.git" ]; then
    LOCAL_COMMIT=$(git -C "$AGENT_OS_CORE_DIR" rev-parse HEAD 2>/dev/null || echo "")
  fi

  # 3. Consultar commit remoto (con timeout portable estricto de 3s)
  AGENT_OS_URL="https://github.com/romensuarezr/agent-os.git"
  if [ -n "$AGENT_OS_CORE_DIR" ] && [ -d "$AGENT_OS_CORE_DIR/.git" ]; then
    DETECTED_URL=$(git -C "$AGENT_OS_CORE_DIR" remote get-url origin 2>/dev/null || echo "")
    [ -n "$DETECTED_URL" ] && AGENT_OS_URL="$DETECTED_URL"
  fi

  REMOTE_COMMIT=""
  if command -v portable_timeout >/dev/null 2>&1; then
    REMOTE_COMMIT=$(portable_timeout 3 git ls-remote "$AGENT_OS_URL" HEAD 2>/dev/null | awk '{print $1}' || echo "")
  else
    REMOTE_COMMIT=$(git ls-remote "$AGENT_OS_URL" HEAD 2>/dev/null | awk '{print $1}' || echo "")
  fi

  HAS_NEW_COMMIT=false
  if [ -n "$REMOTE_COMMIT" ] && [ -n "$LOCAL_COMMIT" ] && [ "$REMOTE_COMMIT" != "$LOCAL_COMMIT" ]; then
    HAS_NEW_COMMIT=true
  fi

  # 3b. §4 bidireccional: desfase local contra VERSION/SHA del core accesible
  # (AGENT_OS_PATH o ../agent-os). Determinista y sin red: compara la versión
  # registrada en last-sync.md contra VERSION del core; si difiere, exige aviso
  # aunque el chequeo remoto (3s) no haya podido resolverse offline.
  CORE_VERSION_DRIFT=false
  CORE_VER_LOCAL=""
  for _vfile in "${AGENT_OS_CORE_DIR:-}/VERSION" "../agent-os/VERSION"; do
    if [ -n "$_vfile" ] && [ -f "$_vfile" ]; then
      CORE_VER_LOCAL=$(tr -d '[:space:]' < "$_vfile" 2>/dev/null || true)
      break
    fi
  done
  SAT_REGISTERED_VER=""
  if [ -f "$LAST_SYNC_FILE" ]; then
    SAT_REGISTERED_VER=$(grep -E '^version:' "$LAST_SYNC_FILE" 2>/dev/null | awk -F': ' '{print $2}' | tr -d '[:space:]' || echo "")
  fi
  if [ -n "$CORE_VER_LOCAL" ] && [ -n "$SAT_REGISTERED_VER" ] && [ "$CORE_VER_LOCAL" != "$SAT_REGISTERED_VER" ]; then
    CORE_VERSION_DRIFT=true
  fi

  # 4. Decidir si se requiere alertar de actualización
  if [ "$HAS_NEW_COMMIT" = "true" ] || [ "$REQUIRES_CHECK_BY_TIME" = "true" ] || [ "$CORE_VERSION_DRIFT" = "true" ]; then
    YELLOW='\033[0;33m'
    NC='\033[0m'
    echo -e "${YELLOW}⚠️  ACTUALIZACIÓN: Hay una nueva versión de Agent OS disponible o han pasado más de 7 días sin sincronizar.${NC}"
    if [ "$CORE_VERSION_DRIFT" = "true" ]; then
      echo "   Versión registrada en el satélite: ${SAT_REGISTERED_VER:-unknown}"
      echo "   Versión actual del core:            ${CORE_VER_LOCAL:-unknown}"
      echo "   Guía: actualiza con bash scripts/agent/sync.sh . --skip-customized"
    fi
    
    # Mostrar cambios recientes si están disponibles
    if [ -f "$AGENT_OS_CORE_DIR/changelog.md" ]; then
      echo "Cambios recientes del core:"
      head -n 15 "$AGENT_OS_CORE_DIR/changelog.md"
    elif [ -f "$CHANGELOG_FILE" ]; then
      echo "Cambios registrados en el changelog local:"
      head -n 15 "$CHANGELOG_FILE"
    fi
    echo ""
    
    # Comprobar si la ejecución es interactiva (humana) o desatendida (agente / CI / subproceso)
    if [ ! -t 0 ] || [ "${NON_INTERACTIVE:-false}" = "true" ] || [ "${AGENT_OS_NON_INTERACTIVE:-0}" = "1" ]; then
      echo "CORE_UPDATE_AVAILABLE: true"
      echo "ℹ️  Ejecución desatendida/agente detectada: actualización pospuesta para evaluación en sprint-planning (bash scripts/agent/sync.sh . --skip-customized --dry-run)."
    else
      # Preguntar de forma interactiva
      echo -n "¿Actualizar agent-os ahora? (sync / skip): "
      # timeout de 10 segundos para lectura por si se ejecuta de forma no interactiva
      if read -r -t 10 response; then
        response=$(echo "$response" | tr '[:upper:]' '[:lower:]' | xargs)
      else
        response="skip"
        echo "skip (timeout)"
      fi
      
      if [ "$response" = "sync" ] && [ -f "scripts/agent/sync.sh" ]; then
        echo "Ejecutando sincronización..."
        if [ -n "$AGENT_OS_CORE_DIR" ] && [ -d "$AGENT_OS_CORE_DIR/.git" ]; then
          bash scripts/agent/sync.sh . --skip-customized
        else
          bash scripts/agent/sync.sh --remote . --skip-customized
        fi
      else
        # Registrar skipped en last-sync.md
        mkdir -p "$(dirname "$LAST_SYNC_FILE")"
        echo "skipped: $(date +%Y-%m-%d)" > "$LAST_SYNC_FILE"
        echo "Sincronización pospuesta."
      fi
    fi
    echo "--------------------------------------------------------"
  fi

  # 5. Comprobar si existen archivos deprecados conocidos
  DEPRECATED_KNOWN=("docs/IMPLEMENTED.md" ".agents/workflows/core-planning.md")
  FOUND_DEPRECATED_KNOWN=()
  for dep_k in "${DEPRECATED_KNOWN[@]}"; do
    if [ -f "$dep_k" ]; then
      FOUND_DEPRECATED_KNOWN+=("$dep_k")
    fi
  done

  if [ "${#FOUND_DEPRECATED_KNOWN[@]}" -gt 0 ]; then
    YELLOW='\033[0;33m'
    NC='\033[0m'
    echo -e "${YELLOW}⚠️  WARNING: Se detectaron archivos deprecados de Agent OS en este proyecto:${NC}"
    for dep_k in "${FOUND_DEPRECATED_KNOWN[@]}"; do
      echo "    - $dep_k"
    done
    echo "Guía: Ejecuta la sincronización con limpieza para eliminarlos de forma segura:"
    echo "    bash scripts/agent/sync.sh . --cleanup"
    echo "---"
  fi
fi

# Detectar sprints completados pendientes de archivar (guardrail determinista)
if [ -d "docs/sprints" ]; then
  UNARCHIVED_COMPLETED=()
  for sp_f in docs/sprints/sprint-*.md; do
    [ -f "$sp_f" ] || continue
    [[ "$sp_f" == *"-report.md" ]] && continue
    [[ "$sp_f" == *"-research.md" ]] && continue
    [[ "$sp_f" == *"-demo.md" ]] && continue
    [[ "$sp_f" == *"-trial.md" ]] && continue
    if grep -q "✅ Completado" "$sp_f" 2>/dev/null; then
      UNARCHIVED_COMPLETED+=("$(basename "$sp_f")")
    fi
  done
  if [ "${#UNARCHIVED_COMPLETED[@]}" -gt 0 ]; then
    YELLOW='\033[0;33m'
    NC='\033[0m'
    echo -e "${YELLOW}⚠️  SPRINTS COMPLETADOS SIN ARCHIVAR (${#UNARCHIVED_COMPLETED[@]}): ${UNARCHIVED_COMPLETED[*]}${NC}"
    echo "Guía: Archiva antes de abrir trabajo nuevo con: bash scripts/agent/close-sprint.sh --auto"
    echo "---"
  fi
fi

# Guardrail de probes de inferencia gratuita (determinista, sin red ni probes nuevos):
# consume el digest del registro persistido por opencode-models-cleanup.py --digest.
# El --check completo (catálogos + probes) queda bajo demanda, nunca en cada arranque.
CLEANUP_PY=""
for _cand in "scripts/ops/opencode-models-cleanup.py" "$SCRIPT_DIR/../ops/opencode-models-cleanup.py"; do
  if [ -f "$_cand" ]; then
    CLEANUP_PY="$_cand"
    break
  fi
done
if [ -n "$CLEANUP_PY" ] && command -v python3 >/dev/null 2>&1; then
  if command -v portable_timeout >/dev/null 2>&1; then
    MODEL_DIGEST=$(portable_timeout 10 python3 "$CLEANUP_PY" --digest 2>/dev/null || true)
  else
    MODEL_DIGEST=$(python3 "$CLEANUP_PY" --digest 2>/dev/null || true)
  fi
  case "$MODEL_DIGEST" in
    *MODEL_PROBES_PENDING_APPLY*|*MODEL_PROBES_ESTIMATED_CTX*|*MODEL_PROBES_STALE*)
      YELLOW='\033[0;33m'
      NC='\033[0m'
      echo -e "${YELLOW}⚠️  INFERENCIA GRATUITA — pendientes del registro de probes:${NC}"
      echo "$MODEL_DIGEST"
      echo "Guía: revisa con 'python3 scripts/ops/opencode-models-cleanup.py --check --discover freellmapi --discover omniroute' (sin aplicar hasta aprobar el informe)."
      echo "---"
      ;;
  esac
fi

# Chequeo local offline ($0 tokens, fail-soft) del inventario de modelos
INVENTORY_FILE=".agents/config/model-inventory.yaml"
if [ -f "$INVENTORY_FILE" ] && command -v python3 >/dev/null 2>&1; then
  INV_RESULT=$(
    python3 - "$INVENTORY_FILE" 2>/dev/null << 'PYEOF' || true
import sys
import yaml
from datetime import datetime, timezone

inv_file = sys.argv[1]
try:
    with open(inv_file, 'r') as f:
        inv = yaml.safe_load(f)
except Exception:
    print("MODEL_INVENTORY_STALE")
    sys.exit(0)

if 'generated_at' not in inv or inv['generated_at'] is None:
    print("MODEL_INVENTORY_STALE")
    sys.exit(0)

def parse_iso(dt_str):
    dt_str = dt_str.rstrip('Z')
    if '+' in dt_str or ('-' in dt_str[10:]):
        return datetime.fromisoformat(dt_str)
    else:
        return datetime.fromisoformat(dt_str).replace(tzinfo=timezone.utc)

try:
    gen_at = parse_iso(inv['generated_at'])
except Exception:
    print("MODEL_INVENTORY_STALE")
    sys.exit(0)

now_utc = datetime.now(timezone.utc)
age_days = (now_utc - gen_at).total_seconds() / 86400.0

if age_days >= 7:
    print("MODEL_INVENTORY_STALE")
else:
    print("MODEL_INVENTORY_OK")
PYEOF
  )
  case "$INV_RESULT" in
    *MODEL_INVENTORY_STALE*)
      YELLOW='\033[0;33m'
      NC='\033[0m'
      echo -e "${YELLOW}⚠️  MODEL_INVENTORY_STALE: El inventario de modelos (.agents/config/model-inventory.yaml) tiene >= 7 días o es inválido.${NC}"
      echo "Guía: python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out"
      echo "---"
      ;;
    *MODEL_INVENTORY_MISSING*)
      YELLOW='\033[0;33m'
      NC='\033[0m'
      echo -e "${YELLOW}⚠️  MODEL_INVENTORY_MISSING: No existe .agents/config/model-inventory.yaml.${NC}"
      echo "Guía: python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out"
      echo "---"
      ;;
  esac
elif [ ! -f "$INVENTORY_FILE" ]; then
  YELLOW='\033[0;33m'
  NC='\033[0m'
  echo -e "${YELLOW}⚠️  MODEL_INVENTORY_MISSING: No existe .agents/config/model-inventory.yaml.${NC}"
  echo "Guía: python3 scripts/ops/opencode-models-cleanup.py --check --inventory-out"
  echo "---"
fi

LOCK_FILE=".agent-session.lock"

if [ -f "$LOCK_FILE" ]; then
  # Verificar que el archivo no es la plantilla comentada (status = "template")
  STATUS=$(grep -o '"status"[[:space:]]*:[[:space:]]*"[^"]*"' "$LOCK_FILE" 2>/dev/null | grep -o '"[^"]*"$' | tr -d '"' || echo "")
  if [ "$STATUS" = "template" ] || [ -z "$STATUS" ]; then
    echo "NO_ACTIVE_SESSION"
    exit 0
  fi
  cat "$LOCK_FILE"
  exit 1
else
  # Sin lock activo: comprobar si hay cambios en src/ sin commitear
  # Esto puede indicar que el agente actuó sin haber recibido APROBADO
  if git rev-parse --git-dir > /dev/null 2>&1; then
    UNSTAGED=$(git diff --name-only 2>/dev/null | grep '^src/' | head -5 || true)
    STAGED=$(git diff --cached --name-only 2>/dev/null | grep '^src/' | head -5 || true)
    if [ -n "$UNSTAGED" ] || [ -n "$STAGED" ]; then
      YELLOW='\033[0;33m'
      NC='\033[0m'
      echo -e "${YELLOW}WARNING: Hay cambios en src/ sin lock activo — el agente puede haber actuado sin aprobación.${NC}"
      echo "Archivos afectados:"
      [ -n "$UNSTAGED" ] && echo "  Sin stagear: $UNSTAGED"
      [ -n "$STAGED" ]   && echo "  Stageados:   $STAGED"
      echo -e "${YELLOW}Guía: Revisa con 'git diff' antes de continuar. Si los cambios son válidos, crea la sesión mediante /session-start.${NC}"
      echo "---"
    fi
  fi
  echo "NO_ACTIVE_SESSION"
  exit 0
fi

