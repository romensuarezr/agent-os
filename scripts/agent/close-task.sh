#!/usr/bin/env bash
# close-task.sh — Commit atómico de cierre de tarea
# Uso: bash scripts/agent/close-task.sh
# El script deriva TASK_ID y mensaje del nombre de la rama activa.
# Formato de rama esperado: feat/T-026-descripcion-de-la-tarea
# PREREQUISITO: El agente ya editó sprint-XX.md y task-XXX.md antes de llamar a este script.
# Para saltar la guardia de sprint: SKIP_SPRINT_CHECK=1 bash scripts/agent/close-task.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "close-task.sh" \
      "bash scripts/agent/close-task.sh [TASK_ID] [mensaje]" \
      "Ejecuta el cierre formal y commit atómico de una tarea, archivando su task file y liberando el lock de sesión." \
      "[TASK_ID]                Identificador opcional de la tarea (por defecto se deduce del nombre de la rama feat/T-XXX-...)" \
      "[mensaje]                Mensaje opcional de commit (por defecto: 'tipo(TASK_ID): descripcion')" \
      "-m, --message            Flag alternativo para especificar el mensaje de commit" \
      "--skip-diff-review       Omite la compuerta de evaluación de diff previa al commit (no aplica en Régimen Desatendido A sellado en el sprint: el juez es obligatorio, T-287)" \
      "--override-reason <txt>  Permite cerrar con SIN_REVISOR (solo en Régimen Desatendido) registrando bypass en ledger; exige motivo no vacío" \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/close-task.sh" \
      "ejemplo: bash scripts/agent/close-task.sh \"feat(scope): descripcion\"" \
      "ejemplo: bash scripts/agent/close-task.sh T-026 \"feat(marketplace): acuerdo detail\"" \
      "ejemplo: SKIP_SPRINT_CHECK=1 bash scripts/agent/close-task.sh" \
      "ejemplo: bash scripts/agent/close-task.sh --override-reason \"operador autoriza cierre sin revisor\""
  fi
done

ROOT="$(git rev-parse --show-toplevel)"
BRANCH=$(git -C "$ROOT" branch --show-current)

CUSTOM_MSG=""
EXPLICIT_TASK_ID=""
OVERRIDE_REASON=""

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      # Ya atendido por show_help
      exit 0
      ;;
    -m|--message)
      shift
      CUSTOM_MSG="${1:-}"
      shift
      ;;
    --skip-diff-review)
      SKIP_DIFF_REVIEW=1
      shift
      ;;
    --override-reason)
      shift
      OVERRIDE_REASON="${1:-}"
      shift
      ;;
    --override-reason=*)
      OVERRIDE_REASON="${1#--override-reason=}"
      shift
      ;;
    T-[0-9]*|[0-9]*)
      if [ -z "$EXPLICIT_TASK_ID" ]; then
        EXPLICIT_TASK_ID="$1"
      else
        CUSTOM_MSG="${CUSTOM_MSG:+${CUSTOM_MSG} }$1"
      fi
      shift
      ;;
    *)
      CUSTOM_MSG="${CUSTOM_MSG:+${CUSTOM_MSG} }$1"
      shift
      ;;
  esac
done

# Derivar TASK_NUM y TASK_ID (explícito o deducido de la rama)
if [ -n "$EXPLICIT_TASK_ID" ]; then
  TASK_NUM=$(echo "$EXPLICIT_TASK_ID" | sed 's/^T-//')
  TASK_ID="T-${TASK_NUM}"
else
  TASK_NUM=$(echo "$BRANCH" | sed -n 's/.*T-\([0-9][0-9]*\).*/\1/p')
  if [ -z "$TASK_NUM" ]; then
    RED='\033[0;31m'
    NC='\033[0m'
    echo -e "${RED}❌ ERROR: No se puede derivar el TASK_ID desde la rama: $BRANCH${NC}"
    echo -e "${RED}Guía: Cambia el nombre de la rama actual usando: git branch -m feat/T-XXX-descripcion o pásalo como argumento: bash scripts/agent/close-task.sh T-XXX${NC}"
    exit 1
  fi
  TASK_ID="T-${TASK_NUM}"
fi

# Derivar mensaje de commit (personalizado o convención estándar tipo(scope): descripción)
if [ -n "$CUSTOM_MSG" ]; then
  if echo "$CUSTOM_MSG" | grep -q "$TASK_ID"; then
    MESSAGE="$CUSTOM_MSG"
  else
    MESSAGE="${CUSTOM_MSG} (${TASK_ID})"
  fi
else
  if echo "$BRANCH" | grep -qE '^[a-zA-Z0-9_-]+/T-[0-9]+'; then
    BRANCH_TYPE=$(echo "$BRANCH" | sed -n 's|^\([a-zA-Z0-9_-]*\)/T-.*|\1|p')
    [ -z "$BRANCH_TYPE" ] && BRANCH_TYPE="feat"
    BRANCH_DESC=$(echo "$BRANCH" | sed -n "s|.*T-${TASK_NUM}-\(.*\)|\1|p" | tr '-' ' ')
    [ -z "$BRANCH_DESC" ] && BRANCH_DESC="cierre de tarea"

    MESSAGE="${BRANCH_TYPE}(${TASK_ID}): ${BRANCH_DESC}"
  else
    MESSAGE="feat(${TASK_ID}): cierre de tarea ${TASK_ID}"
  fi
fi

TASK_FILE="$ROOT/.agents/tasks/task-${TASK_NUM}.md"
ARCHIVE_DIR="$ROOT/.agents/tasks/_archived"
LOCK="$ROOT/.agent-session.lock"

echo "🔄 Cerrando $TASK_ID desde rama $BRANCH..."

# 1. Verificar que el task file existe
if [ ! -f "$TASK_FILE" ]; then
  RED='\033[0;31m'
  NC='\033[0m'
  echo -e "${RED}❌ ERROR: No encontrado: $TASK_FILE${NC}"
  echo -e "${RED}Guía: Verifica si la tarea ya fue archivada en .agents/tasks/_archived/ o si el número en el nombre de la rama es correcto.${NC}"
  exit 1
fi

# 1a. Caja declarada + verificación previa de juez (T-287)
# La caja del task file es la única fuente de staging (§2) y el juez debe dar
# PASS ANTES de marcar ✅ en sprint/task (§1b). Equivalente al juez ya usado en
# el repo: la compuerta de diff con deliberate-plan.sh --diff; CONSENSO = PASS.
# SIN_REVISOR (deliberation ausente o con veredicto SIN_REVISOR) bloquea el
# cierre en régimen desatendido sin tocar sprint ni task file.
# Régimen desatendido = sprint que contiene la tarea con el Régimen
# Desatendido sellado en planning (mención de régimen desatendido/Opción D),
# o AGENT_OS_UNATTENDED=1 explícito. Sin régimen sellado (repos legacy o
# sandboxes sin declaración) se conserva el comportamiento histórico de la
# compuerta de diff (SIN_REVISOR degrada con aviso, §1a rama inferior).
CAJA_FILES=""
if [ -f "$TASK_FILE" ]; then
  CAJA_FILES=$(awk '/^##[[:space:]]+Caja[[:space:]]+de[[:space:]]+archivos/{f=1;next} /^##[[:space:]]/{if(f) exit} f' "$TASK_FILE" 2>/dev/null | sed -n -e 's/^[[:space:]]*-[[:space:]]*`\([^`]*\)`.*/\1/p' -e 's/^[[:space:]]*-[[:space:]]*\([A-Za-z0-9_][A-Za-z0-9_.\/-]*\)[[:space:]]*$/\1/p' || true)
fi

UNATTENDED_REGIME=false
if [ "${AGENT_OS_UNATTENDED:-0}" = "1" ]; then
  UNATTENDED_REGIME=true
else
  for _sprint_cand in "$ROOT"/docs/sprints/sprint-*.md "$ROOT"/docs/sprints/_archived/sprint-*.md; do
    [ -f "$_sprint_cand" ] || continue
    case "$_sprint_cand" in *-research.md|*-report.md|*-trial.md|*-demo.md) continue ;; esac
    if grep -qE "^\|[[:space:]]*(\*\*)?${TASK_ID}(\*\*)?" "$_sprint_cand" 2>/dev/null \
       && grep -qiE "régimen|regimen" "$_sprint_cand" 2>/dev/null \
       && grep -qiE "desatendid|opción d|opcion d" "$_sprint_cand" 2>/dev/null; then
      UNATTENDED_REGIME=true
      break
    fi
  done
fi

DELIB_TASK_FILE="$ROOT/.agents/context/deliberation-${TASK_ID}.json"
DELIB_GENERIC_FILE="$ROOT/.agents/context/plan-deliberation.json"
DELIB_ACTIVE_FILE=""
[ -f "$DELIB_TASK_FILE" ] && DELIB_ACTIVE_FILE="$DELIB_TASK_FILE"
if [ -z "$DELIB_ACTIVE_FILE" ] && [ -f "$DELIB_GENERIC_FILE" ]; then
  DELIB_ACTIVE_FILE="$DELIB_GENERIC_FILE"
fi
# Evidencia explícita previa: en régimen desatendido, una deliberation
# SIN_REVISOR bloquea siempre, incluso con --skip-diff-review (el revisor ya
# se pronunció y no responde). Sin régimen sellado se conserva la degradación
# histórica de la compuerta de diff (§1a rama inferior).
if [ "$UNATTENDED_REGIME" = "true" ] && [ -n "$DELIB_ACTIVE_FILE" ]; then
  DELIB_VERDICT_PRE=$(python3 -c 'import json, sys
try:
    print(json.load(open(sys.argv[1])).get("verdict", ""))
except Exception:
    print("")' "$DELIB_ACTIVE_FILE" 2>/dev/null || echo "")
  if [ "$DELIB_VERDICT_PRE" = "SIN_REVISOR" ]; then
    # Override declarado (T-289): con --override-reason no vacío la guardia
    # previa no bloquea; el bypass se registra en la compuerta de diff (§1a
    # inferior), que vuelve a dar SIN_REVISOR. Sin motivo, bloqueo intacto.
    _override_trimmed="$(printf '%s' "$OVERRIDE_REASON" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    if [ -z "$_override_trimmed" ]; then
      RED='\033[0;31m'
      NC='\033[0m'
      echo -e "${RED}❌ CIERRE BLOQUEADO (T-287): deliberation ${DELIB_ACTIVE_FILE} con veredicto SIN_REVISOR.${NC}" >&2
      echo -e "${RED}   Sin revisor no hay cierre en régimen desatendido: parada a humano, sin tocar sprint ni task file.${NC}" >&2
      echo -e "${RED}   Usa --override-reason \"<motivo>\" para autorizar el cierre (queda en bypass-ledger.jsonl).${NC}" >&2
      exit 1
    fi
    echo "⚠️  Deliberation SIN_REVISOR con override declarado: el bypass se registrará en la compuerta de diff."
  fi
fi

# En régimen desatendido el juez es obligatorio: --skip-diff-review no puede
# eludir la verificación previa ni el bloqueo SIN_REVISOR (T-287).
if [ "$UNATTENDED_REGIME" = "true" ] && [ "${SKIP_DIFF_REVIEW:-0}" = "1" ]; then
  RED='\033[0;31m'; NC='\033[0m'
  echo -e "${RED}❌ CIERRE BLOQUEADO (T-287): --skip-diff-review no aplica en Régimen Desatendido.${NC}" >&2
  echo -e "${RED}   Sin verificación previa de juez PASS no se marca ✅ ni se archiva: parada a humano.${NC}" >&2
  exit 1
fi

# Compuerta de evaluación de diff previa al commit (histórica §1c, T-253),
# ahora ejecutada como verificación de juez ANTES de cualquier marcado (§1b).
if [ "${SKIP_DIFF_REVIEW:-0}" != "1" ]; then
  DELIBERATE_SCRIPT="$SCRIPT_DIR/deliberate-plan.sh"
  if [ -f "$DELIBERATE_SCRIPT" ] && [ -x "$DELIBERATE_SCRIPT" ]; then
    echo "🔍 [Compuerta Pre-Merge] Evaluando diff de $TASK_ID con deliberate-plan.sh --diff..."
    MERGE_BASE="$(git -C "$ROOT" merge-base HEAD multi-agent 2>/dev/null || echo "")"
    HEAD_COMMIT="$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo "")"
    if [ -n "$MERGE_BASE" ] && [ "$MERGE_BASE" != "$HEAD_COMMIT" ]; then
      BASE_REF="$MERGE_BASE"
    else
      BASE_REF="HEAD"
    fi

    # Intent-to-add acotado a la caja + task file (T-287): nuevos ficheros de
    # la caja visibles para el diff sin stagear ciegamente todo el árbol.
    for _cf in $CAJA_FILES; do
      git -C "$ROOT" add -N -- "$_cf" 2>/dev/null || true
    done
    git -C "$ROOT" add -N -- ".agents/tasks/task-${TASK_NUM}.md" 2>/dev/null || true

    DIFF_ERR="$(mktemp)"
    if ! DIFF_VERDICT_JSON="$(bash "$DELIBERATE_SCRIPT" --task-id "$TASK_ID" --diff "$BASE_REF" --json 2>"$DIFF_ERR")"; then
      RED='\033[0;31m'; NC='\033[0m'
      echo -e "${RED}❌ ERROR (Compuerta Pre-Merge): Falló la ejecución de deliberate-plan.sh (fail-closed).${NC}" >&2
      [ -s "$DIFF_ERR" ] && cat "$DIFF_ERR" >&2
      rm -f "$DIFF_ERR"
      exit 1
    fi
    rm -f "$DIFF_ERR"

    DIFF_VERDICT="$(python3 -c 'import json, sys
try:
    d = json.loads(sys.argv[1])
    print(d.get("verdict", "ERROR"))
except Exception:
    print("ERROR")' "$DIFF_VERDICT_JSON" 2>/dev/null || echo "ERROR")"

    if [ "$DIFF_VERDICT" = "CONSENSO" ]; then
      echo "✅ Compuerta Pre-Merge superada: Veredicto diff $DIFF_VERDICT (juez PASS)"
    elif [ "$DIFF_VERDICT" = "SIN_REVISOR" ] && [ "$UNATTENDED_REGIME" = "false" ]; then
      echo "⚠️  Compuerta Pre-Merge: Revisor offline (SIN_REVISOR), avanzando con verificación de centinelas."
    elif [ "$DIFF_VERDICT" = "SIN_REVISOR" ]; then
      # --override-reason permite el cierre con SIN_REVISOR registrando bypass en ledger
      if [ -n "$OVERRIDE_REASON" ]; then
        # Validar que el motivo no esté vacío tras trim
        _trimmed="$(printf '%s' "$OVERRIDE_REASON" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
        if [ -z "$_trimmed" ]; then
          RED='\033[0;31m'
          NC='\033[0m'
          echo -e "${RED}❌ ERROR: --override-reason requiere un motivo no vacío.${NC}" >&2
          exit 1
        fi
        # Registrar bypass en ledger
        source "$SCRIPT_DIR/lib/log-bypass.sh" 2>/dev/null || {
          RED='\033[0;31m'
          NC='\033[0m'
          echo -e "${RED}❌ ERROR: no se encuentra lib/log-bypass.sh; no se puede registrar bypass.${NC}" >&2
          exit 1
        }
        BYPASS_ID=$(log_bypass --id "${TASK_ID}-override-$(date -u +%Y%m%dT%H%M%SZ)" --task "$TASK_ID" --source "close-task-override" --reason "$_trimmed" --description "Override SIN_REVISOR en régimen desatendido" --operator "operador" --commit "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo 'unknown')" --notes "Override declarado para permitir cierre con deliberación SIN_REVISOR")
        if [ $? -ne 0 ]; then
          RED='\033[0;31m'
          NC='\033[0m'
          echo -e "${RED}❌ ERROR: falló el registro del bypass en ledger.${NC}" >&2
          exit 1
        fi
        echo "📒 Bypass registrado: $BYPASS_ID (override-reason, ver bypass-ledger.jsonl)"
        # Añadir motivo al mensaje de commit
        MESSAGE="${MESSAGE} [override: ${_trimmed}]"
      else
        RED='\033[0;31m'
        NC='\033[0m'
        echo -e "${RED}❌ CIERRE BLOQUEADO (T-287): juez SIN_REVISOR en régimen desatendido.${NC}" >&2
        echo -e "${RED}   Deliberation ausente o sin veredicto: parada a humano, sin marcar ✅ ni archivar.${NC}" >&2
        echo -e "${RED}   Usa --override-reason \"<motivo>\" para autorizar el cierre (queda en bypass-ledger.jsonl).${NC}" >&2
        exit 1
      fi
    else
      RED='\033[0;31m'
      YELLOW='\033[0;33m'
      NC='\033[0m'
      OBJECTIONS="$(python3 -c 'import json, sys
try:
    d = json.loads(sys.argv[1])
    print("\n".join("  • " + str(o) for o in d.get("objections", [])))
except Exception:
    pass' "$DIFF_VERDICT_JSON" 2>/dev/null || true)"
      CORRECTIONS="$(python3 -c 'import json, sys
try:
    d = json.loads(sys.argv[1])
    print("\n".join("  • " + str(c) for c in d.get("corrections", [])))
except Exception:
    pass' "$DIFF_VERDICT_JSON" 2>/dev/null || true)"

      echo -e "${RED}❌ CIERRE BLOQUEADO por compuerta de evaluación de diff (${DIFF_VERDICT}):${NC}"
      [ -n "$OBJECTIONS" ] && echo -e "${RED}Objeciones del evaluador:${NC}\n$OBJECTIONS"
      [ -n "$CORRECTIONS" ] && echo -e "${YELLOW}Correcciones requeridas:${NC}\n$CORRECTIONS"
      if [ "$UNATTENDED_REGIME" = "true" ]; then
        echo -e "${YELLOW}Guía: Corrige las desviaciones; en Régimen Desatendido no hay cierre sin juez PASS (--skip-diff-review no aplica).${NC}"
      else
        echo -e "${YELLOW}Guía: Corrige las desviaciones o ejecuta con --skip-diff-review si es una tarea documental excepcional.${NC}"
      fi
      exit 1
    fi
  fi
fi

# 1b. Guardia y auto-actualización determinista de estado en sprint file y task file ($0 tokens)
if [ "${SKIP_SPRINT_CHECK:-0}" != "1" ]; then
  # Localizar dinámicamente el sprint file que contiene la tarea (en docs/sprints/ activo o archivado)
  SPRINT_ACTIVE=$(grep -lE "^\|[[:space:]]*(\*\*)?${TASK_ID}(\*\*)?" "$ROOT/docs/sprints"/sprint-*.md 2>/dev/null | grep -v "research" | head -1 || true)
  if [ -z "$SPRINT_ACTIVE" ]; then
    SPRINT_ACTIVE=$(grep -lE "^\|[[:space:]]*(\*\*)?${TASK_ID}(\*\*)?" "$ROOT/docs/sprints/_archived"/sprint-*.md 2>/dev/null | grep -v "research" | head -1 || true)
  fi
  if [ -z "$SPRINT_ACTIVE" ]; then
    # Fallback al sprint más reciente si no se encuentra explícitamente
    SPRINT_ACTIVE=$(ls "$ROOT/docs/sprints"/sprint-[0-9][0-9]*.md 2>/dev/null \
      | grep -v "research" | sort -V | tail -1 || true)
  fi

  if [ -n "$SPRINT_ACTIVE" ] && [ -f "$SPRINT_ACTIVE" ]; then
    if grep -qE "^\|[[:space:]]*(\*\*)?${TASK_ID}(\*\*)?" "$SPRINT_ACTIVE" 2>/dev/null; then
      if ! grep -E "^\|[[:space:]]*(\*\*)?${TASK_ID}(\*\*)?" "$SPRINT_ACTIVE" | grep -qiE "✅|🟢[[:space:]]*(Completad[oa]|Done|Hecho)|(Completad[oa]|Done)"; then
        # Auto-marcar la tarea como ✅ Hecho en el sprint file activo (ahorra tokens al LLM)
        if [[ "$SPRINT_ACTIVE" != *"/_archived/"* ]]; then
          sed -i -E "/^\|[[:space:]]*(\*\*)?${TASK_ID}(\*\*)?/ s/(⬜[[:space:]]*Pendiente|🟡[[:space:]]*En[[:space:]]*curso|⏸[[:space:]]*Pausada|PENDIENTE)/✅ Hecho/" "$SPRINT_ACTIVE"
        fi
      fi
      if ! grep -E "^\|[[:space:]]*(\*\*)?${TASK_ID}(\*\*)?" "$SPRINT_ACTIVE" | grep -qiE "✅|🟢[[:space:]]*(Completad[oa]|Done|Hecho)|(Completad[oa]|Done)"; then
        YELLOW='\033[0;33m'
        NC='\033[0m'
        echo ""
        echo -e "${YELLOW}⚠️  GUARDIA SPRINT: $TASK_ID no está marcada como completada en $(basename "$SPRINT_ACTIVE")${NC}"
        echo -e "${YELLOW}Guía: Abre el sprint file y marca la tarea con ✅ en lugar de ⬜ o ⏸. Si es intencionadamente, ejecuta: SKIP_SPRINT_CHECK=1 bash scripts/agent/close-task.sh${NC}"
        echo ""
        exit 1
      else
        echo "✅ Sprint check: $TASK_ID marcada como completada en $(basename "$SPRINT_ACTIVE")"
      fi

      # Si todas las tareas del sprint activo ya están ✅, marcar ## Estado como ✅ Completado
      if [[ "$SPRINT_ACTIVE" != *"/_archived/"* ]]; then
        SP_TOTAL=$( (grep -E "^\|[[:space:]]*(\*\*)?T-|^-[[:space:]]*\[[ x/]\]" "$SPRINT_ACTIVE" 2>/dev/null || true) | wc -l | tr -d '[:space:]')
        SP_DONE=$( (grep -E "^\|[[:space:]]*(\*\*)?T-|^-[[:space:]]*\[[ x/]\]" "$SPRINT_ACTIVE" 2>/dev/null || true) | (grep -E "✅|🟢 Completada|\[x\]" 2>/dev/null || true) | wc -l | tr -d '[:space:]')
        if [ "$SP_TOTAL" -gt 0 ] && [ "$SP_DONE" -eq "$SP_TOTAL" ]; then
          sed -i -E "s/^(🟡[[:space:]]*En[[:space:]]*curso|⬜[[:space:]]*Pendiente|ACTIVO|EN CURSO)/✅ Completado/" "$SPRINT_ACTIVE"
        fi
      fi
    fi
  fi
else
  YELLOW='\033[0;33m'
  NC='\033[0m'
  echo -e "${YELLOW}⚠️  SKIP_SPRINT_CHECK=1 activo — guardia de sprint omitida.${NC}"
fi

# Auto-marcar cierre de sesión en task-XXX.md si existe en .agents/tasks/
TASK_NUM="${TASK_ID#T-}"
TASK_FILE_AUTO="$ROOT/.agents/tasks/task-${TASK_NUM}.md"
if [ -f "$TASK_FILE_AUTO" ]; then
  sed -i 's/^- \[ \] Sesión cerrada correctamente/- [x] Sesión cerrada correctamente/' "$TASK_FILE_AUTO" 2>/dev/null || true
  sed -i 's/^- \*\*Estado\*\*: PENDIENTE/- **Estado**: COMPLETADA/' "$TASK_FILE_AUTO" 2>/dev/null || true
fi

# ===== §2 Flujo bidireccional: detección en satélites =====
# Solo en satélites (no en el core agent-os): si existe
# .agents/context/last-sync.md o el repo no es agent-os, revisar los archivos
# tocados en el diff/stage. Ignora los listados en
# .agents/config/local-assets.txt (activos propios no promocionables).
# Si hay cambios en assets del core, avisa al operador sin bloquear el cierre.
IS_CORE_REPO=false
_CT_REPO_NAME=$(basename "$ROOT" 2>/dev/null || echo "")
[ "$_CT_REPO_NAME" = "agent-os" ] && IS_CORE_REPO=true
_CT_IS_SATELLITE=false
if [ "$IS_CORE_REPO" = "false" ]; then
  _CT_IS_SATELLITE=true
fi
if [ -f "$ROOT/.agents/context/last-sync.md" ] && [ "$IS_CORE_REPO" = "false" ]; then
  _CT_IS_SATELLITE=true
fi
if [ "$_CT_IS_SATELLITE" = "true" ]; then
  _CT_STAGED=$(git -C "$ROOT" diff --cached --name-only 2>/dev/null | grep -v '^$' || true)
  _CT_MODIFIED=$(git -C "$ROOT" diff --name-only 2>/dev/null | grep -v '^$' || true)
  _CT_TOUCHED=""
  [ -n "$_CT_STAGED" ] && _CT_TOUCHED="$_CT_STAGED"
  if [ -n "$_CT_MODIFIED" ]; then
    while IFS= read -r _f; do
      [ -z "$_f" ] && continue
      case "
$_CT_STAGED
" in
        *"
$_f
"*) ;;
        *) _CT_TOUCHED="${_CT_TOUCHED}
$_f" ;;
      esac
    done <<< "$_CT_MODIFIED"
  fi
  _CT_LOCAL=""
  if [ -f "$ROOT/.agents/config/local-assets.txt" ]; then
    _CT_LOCAL=$(tr -d '\r' < "$ROOT/.agents/config/local-assets.txt" 2>/dev/null || true)
  fi
  _CT_CANDIDATES=""
  while IFS= read -r _f; do
    [ -z "$_f" ] && continue
    # Ignorar activos propios del satélite listados en local-assets.txt
    _ct_skip=false
    if [ -n "$_CT_LOCAL" ]; then
      while IFS= read -r _asset; do
        [ -z "$_asset" ] && continue
        case "$_asset" in
          \#*) continue ;;
        esac
        if [ "$_f" = "$_asset" ]; then
          _ct_skip=true
          break
        fi
      done <<< "$_CT_LOCAL"
    fi
    [ "$_ct_skip" = "true" ] && continue
    case "$_f" in
      scripts/agent/*|.agents/rules/*|.agents/workflows/*|.agents/skills/*)
        _CT_CANDIDATES="${_CT_CANDIDATES}
$_f"
        ;;
    esac
  done <<< "$_CT_TOUCHED"
  if [ -n "$(printf '%s' "$_CT_CANDIDATES" | tr -d '\n' | tr -d ' \t')" ]; then
    _CT_LIST=$(printf '%s\n' "$_CT_CANDIDATES" | grep -v '^$' | sort -u | tr '\n' ' ' | sed 's/[[:space:]]*$//')
    echo ""
    echo "🔔 Detectada mejora/bug en asset compartido o skill promocionable: $_CT_LIST. Ejecuta: bash scripts/agent/contribute.sh . <archivo> --<tipo> --signal"
    echo ""
  fi
fi

# 1c. (T-287) La compuerta de diff/juez se ejecutó en §1a, antes de cualquier
# marcado ✅ (§1b) y del auto-marcado del task file. Aquí no se repite.

# 1d. Eliminar lock ANTES del stage (evita que quede incluido en el commit)
if [ -f "$LOCK" ]; then
  rm "$LOCK"
  echo "🔓 Lock eliminado antes del stage"
fi


# Verificación post-condición del commit, compartida con close-sprint.sh.
# Cargar con source desde la librería del core: la lógica NO se duplica aquí.
# shellcheck source=scripts/agent/lib/verify-commit.sh
source "$SCRIPT_DIR/lib/verify-commit.sh" 2>/dev/null || {
    echo "ERROR: no se encuentra lib/verify-commit.sh; el cierre no puede verificarse." >&2
    exit 1
}

# 2. Stage acotado a la caja (T-287): NUNCA un stage ciego de todo el árbol. Solo se stagean
# los archivos declarados en la sección "Caja de archivos" del task file
# (§1a) más el propio task file que se va a archivar; el sprint file, su
# enlace a _archived/ y el design digest los stagea explícitamente el propio
# script más abajo (§4b/§4c). Lo demás del working tree NO entra al commit.
for _cf in $CAJA_FILES; do
  if [ -e "$ROOT/$_cf" ] || git -C "$ROOT" ls-files --error-unmatch --cached -- "$_cf" >/dev/null 2>&1; then
    git -C "$ROOT" add -- "$_cf"
  fi
done
git -C "$ROOT" add -- ".agents/tasks/task-${TASK_NUM}.md"
# Retirar cualquier intent-to-add previo fuera de la caja (dejado por la
# compuerta §1a solo acota dentro de la caja, pero un add -N histórico podría
# seguir vivo en el índice y colarse como fichero vacío en el commit).
git -C "$ROOT" diff --cached --name-only 2>/dev/null | while IFS= read -r _staged; do
  [ -n "$_staged" ] || continue
  _blob=$(git -C "$ROOT" ls-files -s -- "$_staged" 2>/dev/null | awk '{print $2}')
  [ "$_blob" = "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391" ] || continue
  case "
$CAJA_FILES
.agents/tasks/task-${TASK_NUM}.md
" in
    *"
$_staged
"*) ;;
    *) git -C "$ROOT" reset -q -- "$_staged" 2>/dev/null || true ;;
  esac
done

# 2b. Firewall anti-duplicación antes de cerrar (fail-soft)
INVENTORY_CHECK="$SCRIPT_DIR/inventory-check.sh"
if [ -f "$INVENTORY_CHECK" ] && [ -x "$INVENTORY_CHECK" ]; then
  # Usar keywords derivadas de los archivos en stage para el check
  STAGED_KEYWORDS=$(git -C "$ROOT" diff --cached --name-only 2>/dev/null | sed 's|.*/||; s/\.[^.]*$//' | tr '[:upper:]' '[:lower:]' | tr '-' ' ' | tr '\n' ' ' | sed 's/ $//')
  if [ -n "$STAGED_KEYWORDS" ]; then
    bash "$INVENTORY_CHECK" --staged --quiet "$STAGED_KEYWORDS" 2>/dev/null || true
  fi
fi

# 2c. Recordatorio doc-maintainer si hay cambios en docs/, README.md o changelog.md
DOC_FILES_CHANGED=$(git -C "$ROOT" diff --cached --name-only 2>/dev/null | grep -E '^(docs/|README\.md$|changelog\.md$|CHANGELOG\.md$)' || true)
if [ -n "$DOC_FILES_CHANGED" ]; then
  YELLOW='\033[0;33m'
  NC='\033[0m'
  echo -e "${YELLOW}📝 Recordatorio doc-maintainer: Se detectaron cambios en documentación.${NC}"
  echo -e "${YELLOW}   Verifica: (1) Ubicación canónica correcta, (2) Fecha actualizada en la cabecera.${NC}"
  echo ""
fi

# 3. Verificar que hay algo que commitear. El sprint file lo modifica este
# propio script (§1b marca ✅): se stagea antes del check, porque en tareas
# cuya caja ya está mergeada y cuyo task file no se modifica es el único
# cambio y el check abortaba con «Nada en stage» (cierre T-289).
if [ -n "${SPRINT_ACTIVE:-}" ] && [ -f "$SPRINT_ACTIVE" ]; then
  git -C "$ROOT" add -- "$SPRINT_ACTIVE" 2>/dev/null || true
fi
if git -C "$ROOT" diff --quiet --cached; then
  RED='\033[0;31m'
  NC='\033[0m'
  echo -e "${RED}❌ ERROR: Nada en stage. ¿Ya está todo commitado?${NC}"
  echo -e "${RED}Guía: Realiza cambios en los archivos autorizados y asegúrate de que no se hayan commiteado previamente de forma manual.${NC}"
  exit 1
fi

# 4. Archivar task file (git mv preserva historial)
mkdir -p "$ARCHIVE_DIR"
git -C "$ROOT" mv "$TASK_FILE" "$ARCHIVE_DIR/"
echo "📦 Task file archivado en _archived/"

# 4b. Actualizar el ENLACE de la fila del sprint para que apunte a _archived/.
# Sin esto la tabla queda con un enlace roto y obliga a un commit de reparacion manual.
# Reescritura robusta: maneja enlaces relativos (.agents/tasks/...) y absolutos/file:/// (file:///.agents/tasks/...).
# Idempotente: si ya apunta al destino nuevo, no se toca nada.
TASK_BASENAME="$(basename "$TASK_FILE")"
LINK_UPDATED=false
# El sprint file lo modifica este propio script (§1b: marca ✅/estado; §4b:
# enlace a _archived/): se stagea explícitamente, nunca stage ciego (§2).
if [ -n "${SPRINT_ACTIVE:-}" ] && [ -f "$SPRINT_ACTIVE" ]; then
    git -C "$ROOT" add -- "$SPRINT_ACTIVE" 2>/dev/null || true
fi
if [ -n "${SPRINT_ACTIVE:-}" ] && [ -f "$SPRINT_ACTIVE" ]; then
    UPDATE_RESULT=$(python3 -c '
import sys, re

path = sys.argv[1]
task_base = sys.argv[2]
new_link = f"(.agents/tasks/_archived/{task_base})"

try:
    with open(path, "r", encoding="utf-8") as f:
        content = f.read()

    pattern = rf"\((?:file:///[^\)]*?)?\.agents/tasks/{re.escape(task_base)}\)"
    new_content, count = re.subn(pattern, new_link, content)

    if count > 0:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new_content)
        print("UPDATED")
    elif f"(.agents/tasks/_archived/{task_base})" in content:
        print("ALREADY_ARCHIVED")
    else:
        print("NOT_FOUND")
except Exception as e:
    print(f"ERROR: {e}")
' "$SPRINT_ACTIVE" "$TASK_BASENAME" 2>/dev/null || echo "ERROR")

    if [ "$UPDATE_RESULT" = "UPDATED" ]; then
        git -C "$ROOT" add "$SPRINT_ACTIVE"
        LINK_UPDATED=true
        echo "🔗 Enlace de $TASK_ID actualizado a _archived/ en $(basename "$SPRINT_ACTIVE")"
    elif [ "$UPDATE_RESULT" = "ALREADY_ARCHIVED" ]; then
        LINK_UPDATED=true
    fi
fi
# Limitación conocida y asumida: la búsqueda solo encuentra celdas de tabla
# ("| T-XXX |"). Una tarea listada como elemento de lista no actualiza su enlace.

# 4c. Generar el registro histórico de diseño (design-digest.sh)
# Se canaliza obligatoriamente por lib/redact.sh y se añade al commit atómico.
# Semántica fail-closed: si la generación falla, aborta el cierre sin commit.
DIGEST_SCRIPT="$SCRIPT_DIR/design-digest.sh"
if [ -f "$DIGEST_SCRIPT" ]; then
    echo "📋 Generando digest de diseño para $TASK_ID..."
    if ! bash "$DIGEST_SCRIPT" --task-id "$TASK_ID" --staged --commit-msg "$MESSAGE"; then
        RED='\033[0;31m'; NC='\033[0m'
        echo -e "${RED}❌ ERROR: Falló la generación del digest de diseño para $TASK_ID.${NC}" >&2
        echo -e "${RED}   Semántica fail-closed: sin digest de diseño no hay cierre de tarea. Abortando sin commit.${NC}" >&2
        exit 1
    fi
    DIGEST_FILE="$ROOT/docs/sprints/design-decisions/${TASK_ID}-digest.md"
    if [ -f "$DIGEST_FILE" ]; then
        git -C "$ROOT" add "$DIGEST_FILE"
        echo "📄 Digest de diseño agregado al staging de cierre: docs/sprints/design-decisions/${TASK_ID}-digest.md"
    fi
fi

# 4d. Verificación determinista de higiene de localizadores en staging (T-163)
# Semántica fail-closed: aborta el cierre si hay fugas de secretos, IPs o rutas personales.
LOCATOR_HYGIENE="$SCRIPT_DIR/lib/locator-hygiene.sh"
if [ -f "$LOCATOR_HYGIENE" ]; then
    echo "🔍 Verificando higiene de frontera portable en el staging de cierre..."
    if ! bash "$LOCATOR_HYGIENE" --staged --path "$ROOT"; then
        RED='\033[0;31m'; NC='\033[0m'
        echo -e "${RED}❌ ERROR: Violación de frontera portable o literales privados detectados en el staging de cierre.${NC}" >&2
        echo -e "${RED}   Semántica fail-closed: subsana las rutas personales o secretos antes de cerrar la tarea.${NC}" >&2
        exit 1
    fi
    echo "  ✅ Staging 100% limpio de literales privados."
fi

# 5. Commit atómico único, VALIDADO ANTES de mover el ref
if agent_verify_commit "$ROOT" "$MESSAGE" "_archived/$TASK_BASENAME" "archivado del task file a _archived/"; then
    echo "✅ Commit realizado: $MESSAGE"
else
    exit 1
fi

# 5b. Re-chequeo post-cierre de higiene (T-163)
if [ -f "$LOCATOR_HYGIENE" ]; then
    bash "$LOCATOR_HYGIENE" --path "$ROOT" --tracked-only --quiet 2>/dev/null || true
fi

echo ""
git -C "$ROOT" status --short || true
echo ""
echo "✅ $TASK_ID cerrada correctamente."
echo "   Rama: $BRANCH"
if [ "${SP_TOTAL:-0}" -gt 0 ] && [ "${SP_DONE:-0}" -eq "${SP_TOTAL:-0}" ] && [ -n "${SPRINT_ACTIVE:-}" ] && [[ "$SPRINT_ACTIVE" != *"/_archived/"* ]]; then
    SPRINT_BASE_NAME="$(basename "$SPRINT_ACTIVE" .md)"
    if [ "${AUTO_CLOSE_SPRINT:-0}" = "1" ] && [ -x "$SCRIPT_DIR/close-sprint.sh" ]; then
        echo "🏁 Todas las tareas de $SPRINT_BASE_NAME completadas — ejecutando close-sprint.sh automáticamente..."
        bash "$SCRIPT_DIR/close-sprint.sh" "$SPRINT_BASE_NAME"
    else
        echo "🏁 Sprint completo ($SP_DONE/$SP_TOTAL ✅) — ejecuta: bash scripts/agent/close-sprint.sh $SPRINT_BASE_NAME"
    fi
else
    echo "   Siguiente paso: merge a main o iniciar nueva tarea con /session-start"
fi
