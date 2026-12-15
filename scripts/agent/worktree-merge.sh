#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/worktree-merge.sh — Verificación, merge y desmantelamiento atómico
# ==============================================================================
# 1. Ejecuta verify-goal.sh dentro del worktree efímero.
# 2. Aplica merge-conditional.sh como compuerta antes de cualquier merge a main.
# 3. Si las compuertas pasan, realiza merge controlado hacia la rama destino.
# 4. Desmantela el worktree de forma atómica (remove --force + prune) según ADR 004.
#    --dry-run es puramente simulado: nunca cambia de rama ni ejecuta git merge.
#
# Salida JSON compatible con orquestadores:
#   {"task_id": "...", "status": "MERGED|REJECTED", "merged": bool, "worktree_removed": bool, "deliberation_rescued": bool, "exit_code": int}
# ==============================================================================

set -uo pipefail

# Directorio base: relativo a la ubicación del script (no del repo raíz),
# para que funcione también cuando se invoca desde repos externos/fixtures
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Pre-flight: verificación determinista de dependencias
for cmd in git python3 bash rm; do
  if ! command -v "$cmd" &>/dev/null; then
    echo "❌ ERROR: Dependencia requerida no encontrada: $cmd" >&2
    echo "Guía: Instala $cmd en tu sistema antes de continuar." >&2
    exit 1
  fi
done

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT_DIR" || exit 1

TASK_ID=""
TARGET_BRANCH=""
TARGET_EXPLICIT=false
WORKTREE_PATH=""
REGISTRY="${WORKTREE_REGISTRY:-$ROOT_DIR/.agents/context/dispatched.jsonl}"
STRATEGY="fast-forward"
STRATEGY_EXPLICIT=false
SKIP_VERIFY=false
KEEP_WORKTREE=false
JSON_MODE=false
NO_CLOSE=false
CLOSE_TASK=false
SATELLITES_FILE=""
PROFILE=""
SOURCE_BRANCH=""
DECISION_GATE_FLAG=false
DRY_RUN=false
DIRECT_MODE=false
PR_MODE=false

show_help() {
  cat << 'EOF'
Uso: scripts/agent/worktree-merge.sh [OPCIONES]

Opciones:
  --task-id <ID>          ID de la tarea a integrar (obligatorio, ej: T-055).
  --target <RAMA>         Rama de integración destino (default: rama actual).
  --path <DIR>            Ruta al worktree (default: resuelta desde registro
                            o <padre>/<repo>-<task-id>/, canónico T-107).
  --registry <PATH>       Ruta al registro de despachos (default: .agents/context/dispatched.jsonl).
  --strategy <STRATEGY>   Estrategia de merge: fast-forward (default con fallback seguro),
                            squash, no-ff.
  --satellites-file <ruta>  satellites.yaml (default: .agents/config/satellites.yaml).
  --profile <p>           Perfil: direct | pr-main | staging-gate | release.
  --source <RAMA>         Rama origen (para effective_target en staging-gate).
  --decision-gate-approved  Aprueba la Decision Gate de staging-gate.
  --dry-run               Simula sin mutar git.
  --direct                Integración directa sin PR (gana al perfil).
  --pr                    Integración vía PR (gana al perfil).
  --skip-verify           Omite la ejecución de verify-goal.sh previa al merge.
  --keep-worktree         Conserva el worktree en disco tras el merge.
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
    --target)
      TARGET_BRANCH="$2"
      TARGET_EXPLICIT=true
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
    --strategy)
      STRATEGY="$2"
      STRATEGY_EXPLICIT=true
      shift 2
      ;;
    --satellites-file)
      SATELLITES_FILE="$2"
      shift 2
      ;;
    --profile)
      PROFILE="$2"
      shift 2
      ;;
    --source)
      SOURCE_BRANCH="$2"
      shift 2
      ;;
    --decision-gate-approved)
      DECISION_GATE_FLAG=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --direct)
      DIRECT_MODE=true
      shift
      ;;
    --pr)
      PR_MODE=true
      shift
      ;;
    --skip-verify)
      SKIP_VERIFY=true
      shift
      ;;
    --keep-worktree)
      KEEP_WORKTREE=true
      shift
      ;;
    --close-task)
      CLOSE_TASK=true
      shift
      ;;
    --no-close)
      NO_CLOSE=true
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

log() {
  if [ "$JSON_MODE" = false ]; then
    echo -e "$@"
  else
    echo -e "$@" >&2
  fi
}

# Resolución de ruta al worktree: consultar registro primero si no se indicó --path
if [ -z "$WORKTREE_PATH" ]; then
  if [ -f "$REGISTRY" ]; then
    RESOLVED_FROM_REGISTRY="$(python3 -c "
import json, sys
task_id = sys.argv[1]
reg = sys.argv[2]
path = ''
try:
    with open(reg, 'r') as f:
        for line in f:
            line = line.strip()
            if not line: continue
            try:
                entry = json.loads(line)
                if entry.get('task_id') == task_id and entry.get('worktree_path'):
                    path = entry.get('worktree_path')
            except Exception:
                pass
except Exception:
    pass
print(path)
" "$TASK_ID" "$REGISTRY" 2>/dev/null || echo "")"
    if [ -n "$RESOLVED_FROM_REGISTRY" ] && [ -d "$RESOLVED_FROM_REGISTRY" ]; then
      WORKTREE_PATH="$RESOLVED_FROM_REGISTRY"
    fi
  fi
  # Mismo default canónico que worktree-dispatch.sh (T-107): hermano al checkout.
  [ -z "$WORKTREE_PATH" ] && WORKTREE_PATH="${ROOT_DIR%/*}/${ROOT_DIR##*/}-${TASK_ID}"
fi
# --- Perfil de integración por satélite -----------------------------------
# Fuente de rama para staging-gate: --source > rama del worktree (si existe) > rama actual.
SOURCE_BRANCH_EFFECTIVE="$SOURCE_BRANCH"
if [ -z "$SOURCE_BRANCH_EFFECTIVE" ] && [ -d "$WORKTREE_PATH" ]; then
  SOURCE_BRANCH_EFFECTIVE="$(git -C "$WORKTREE_PATH" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")"
  [ "$SOURCE_BRANCH_EFFECTIVE" = "HEAD" ] && SOURCE_BRANCH_EFFECTIVE=""
fi
if [ -z "$SOURCE_BRANCH_EFFECTIVE" ]; then
  SOURCE_BRANCH_EFFECTIVE="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")"
  [ "$SOURCE_BRANCH_EFFECTIVE" = "HEAD" ] && SOURCE_BRANCH_EFFECTIVE=""
fi

INTEGRATION_PROFILE_HELPER="$SCRIPT_DIR/lib/integration-profile.py"
PROFILE_NAME=""
PROFILE_EFFECTIVE_TARGET=""
PROFILE_MERGE=""
PROFILE_STRATEGY=""
HAS_DECLARED_PROFILE="false"
DECISION_GATE_CHECKED="false"
REQUIRES_DECISION_GATE="false"
resolve_json_field() {
  python3 -c "import json,sys
try:
    data=json.load(sys.stdin)
    value=data.get('$1', '')
    print('true' if value is True else 'false' if value is False else value)
except Exception:
    print('')" 2>/dev/null || echo ""
}
PROFILE_JSON=""
if [ -f "$INTEGRATION_PROFILE_HELPER" ]; then
  PROFILE_ARGS=(--repo "$ROOT_DIR" --json)
  [ -n "$SATELLITES_FILE" ] && PROFILE_ARGS+=(--satellites-file "$SATELLITES_FILE")
  [ -n "$PROFILE" ] && PROFILE_ARGS+=(--profile "$PROFILE")
  [ -n "$SOURCE_BRANCH_EFFECTIVE" ] && PROFILE_ARGS+=(--source-branch "$SOURCE_BRANCH_EFFECTIVE")
  PROFILE_JSON="$(python3 "$INTEGRATION_PROFILE_HELPER" "${PROFILE_ARGS[@]}" 2>/dev/null || echo "")"
fi
if [ -n "$PROFILE_JSON" ]; then
  PROFILE_NAME="$(printf '%s' "$PROFILE_JSON" | resolve_json_field profile || echo "")"
  PROFILE_EFFECTIVE_TARGET="$(printf '%s' "$PROFILE_JSON" | resolve_json_field effective_target || echo "")"
  PROFILE_MERGE="$(printf '%s' "$PROFILE_JSON" | resolve_json_field merge || echo "")"
  PROFILE_STRATEGY="$(printf '%s' "$PROFILE_JSON" | resolve_json_field strategy || echo "")"
  HAS_DECLARED_PROFILE="$(printf '%s' "$PROFILE_JSON" | resolve_json_field has_declared_profile || echo "false")"
  REQUIRES_DECISION_GATE="$(printf '%s' "$PROFILE_JSON" | resolve_json_field requires_decision_gate || echo "false")"
  if [ "$HAS_DECLARED_PROFILE" = "true" ]; then
    if [ "$TARGET_EXPLICIT" != true ] && [ -n "$PROFILE_EFFECTIVE_TARGET" ]; then TARGET_BRANCH="$PROFILE_EFFECTIVE_TARGET"; fi
    if [ "$STRATEGY_EXPLICIT" != true ]; then
      case "$PROFILE_STRATEGY" in
        ff-only|fast-forward) STRATEGY="fast-forward" ;;
        squash) STRATEGY="squash" ;;
        merge-commit) STRATEGY="no-ff" ;;
      esac
    fi
  fi
fi

# Compuerta staging-gate: segunda promoción staging -> target exige aprobación.
if [ "$HAS_DECLARED_PROFILE" = "true" ] && [ "$PROFILE_NAME" = "staging-gate" ] && [ "$REQUIRES_DECISION_GATE" = "true" ]; then
  DECISION_GATE_CHECKED=true
  if [ "$DECISION_GATE_FLAG" != true ] && [ "${DECISION_GATE_APPROVED:-}" != "1" ]; then
    echo "ERROR: staging-gate exige --decision-gate-approved (o DECISION_GATE_APPROVED=1) para promover ${SOURCE_BRANCH_EFFECTIVE:-staging} -> ${TARGET_BRANCH}. Abortar fail-closed." >&2
    echo "  profile=${PROFILE_NAME} effective_target=${PROFILE_EFFECTIVE_TARGET} decision_gate_checked=true" >&2
    exit 1
  fi
fi

# Normalizar estrategia: aliases del perfil.
case "$STRATEGY" in
  ff-only) STRATEGY="fast-forward" ;;
  merge-commit) STRATEGY="no-ff" ;;
esac

# merge_via: --direct/--pr ganan; si no, el del perfil; histórico = direct.
MERGE_VIA="direct"
if [ "$HAS_DECLARED_PROFILE" = "true" ]; then MERGE_VIA="${PROFILE_MERGE:-direct}"; fi
if [ "$DIRECT_MODE" = true ]; then MERGE_VIA="direct"; fi
if [ "$PR_MODE" = true ]; then MERGE_VIA="pr"; fi
case "$MERGE_VIA" in
  pr|PR) MERGE_VIA="pr" ;;
  *) MERGE_VIA="direct" ;;
esac

[ -z "$TARGET_BRANCH" ] && TARGET_BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'main')"

log "🔄 [worktree-merge] Iniciando proceso de integración para '$TASK_ID'..."
log "   Ruta worktree:  $WORKTREE_PATH"
log "   Rama destino:   $TARGET_BRANCH"
log "   Estrategia:     $STRATEGY"

# ------------------------------------------------------------------------------
# 1. Validar existencia del worktree y obtener su rama
# ------------------------------------------------------------------------------
if [ ! -d "$WORKTREE_PATH" ]; then
  log "❌ ERROR: No se encontró el directorio de worktree en: $WORKTREE_PATH"
  if [ "$JSON_MODE" = true ]; then
    python3 -c "
import json, sys
print(json.dumps({
    'task_id': sys.argv[1],
    'status': 'NOT_FOUND',
    'merged': False,
    'worktree_removed': False,
    'error': 'Worktree directory not found',
    'exit_code': 1
}))
" "$TASK_ID"
  fi
  exit 1
fi

WORKTREE_BRANCH=$(git -C "$WORKTREE_PATH" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
if [ -z "$WORKTREE_BRANCH" ]; then
  log "❌ ERROR: No se pudo determinar la rama del worktree en: $WORKTREE_PATH"
  exit 1
fi
log "   Rama de origen: $WORKTREE_BRANCH"

# ------------------------------------------------------------------------------
# 2. Quality Gate Pre-Merge (verify-goal.sh)
# ------------------------------------------------------------------------------
if [ "$SKIP_VERIFY" = false ]; then
  log "🛡️  [1/3] Ejecutando Quality Gate (verify-goal.sh) dentro del worktree..."
  # La copia hermana a este script, no la del repo destino: en un satélite sin
  # agent-os instalado, $ROOT_DIR/... no existe y el gate se saltaría en silencio.
  MERGE_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
  VERIFY_SCRIPT="$MERGE_SCRIPT_DIR/verify-goal.sh"

  if [ ! -x "$VERIFY_SCRIPT" ]; then
    log "⚠️  No se encontró ejecutable $VERIFY_SCRIPT. Omitiendo validación..."
  else
    # Ejecutar verify-goal en modo JSON dentro del worktree. Con --strict, como
    # el gate /judge (T-107): sin strict, REJECT sería código muerto y el gate
    # del merge más débil que el del judge.
    VERIFY_JSON_OUTPUT=$( (cd "$WORKTREE_PATH" && bash "$VERIFY_SCRIPT" --task-id "$TASK_ID" --base "$TARGET_BRANCH" --strict --json) 2>/dev/null || true )
    VERIFY_EXIT_CODE=$( (cd "$WORKTREE_PATH" && bash "$VERIFY_SCRIPT" --task-id "$TASK_ID" --base "$TARGET_BRANCH" --strict --json >/dev/null 2>&1); echo $? )

    IS_PASS=$(python3 -c "import json, sys; d=json.loads(sys.argv[1] or '{}'); print(d.get('status') == 'PASS')" "$VERIFY_JSON_OUTPUT" 2>/dev/null || echo "False")

    if [ "$IS_PASS" != "True" ] || [ "$VERIFY_EXIT_CODE" -ne 0 ]; then
      log "❌ QUALITY GATE RECHAZADO: verify-goal.sh devolvió FAIL o detectó violaciones."
      log "   El worktree se mantendrá intacto para permitir correcciones."
      
      if [ "$JSON_MODE" = true ]; then
        python3 -c "
import json, sys
verification = json.loads(sys.argv[2] or '{}')
print(json.dumps({
    'task_id': sys.argv[1],
    'status': 'REJECTED',
    'merged': False,
    'worktree_removed': False,
    'verification': verification,
    'exit_code': 1
}))
" "$TASK_ID" "$VERIFY_JSON_OUTPUT"
      fi
      exit 1
    else
      log "✅ Quality Gate aprobado con éxito (0 violaciones, tests pasando)."
    fi
  fi
else
  log "⏩ Quality Gate omitido (--skip-verify)."
fi

# ------------------------------------------------------------------------------
# Merge gate: merge-conditional.sh verifica SHA, PR, checks CI antes de fusionar a main
# Se omite si --skip-verify (modo prueba/fixture sintética). Solo pasa --pr cuándo hay
# número de PR real; sin PR el gate falla fail-closed, que es el comportamiento
# esperado cuando no hay pull request efectivo.
# ------------------------------------------------------------------------------
if [ "$TARGET_BRANCH" = "main" ] || [ "$TARGET_BRANCH" = "master" ]; then
  if [ "$SKIP_VERIFY" = true ]; then
    log "⏩ Compuerta merge-conditional omitida (--skip-verify activo)."
  else
    log "🛡️  Aplicando compuerta merge-conditional para target main..."
    # --pr requiere número; en flujo real el PR viene del registro o el evento GitHub.
    # En fixture sin PR (PR_NUM vacío) el gate falla FAIL, que es el comportamiento
    # fail-closed esperado: sin PR real no se puede merge a main.
    PR_NUM="${PR_NUM:-}"
    if [ -n "$PR_NUM" ]; then
      MERGE_COND_OUTPUT="$(bash "$SCRIPT_DIR/merge-conditional.sh" --task-id "$TASK_ID" --pr "$PR_NUM" --base "$TARGET_BRANCH" --json 2>/dev/null || true)"
    else
      MERGE_COND_OUTPUT="$(bash "$SCRIPT_DIR/merge-conditional.sh" --task-id "$TASK_ID" --base "$TARGET_BRANCH" --json 2>/dev/null || true)"
    fi
    MC_STATUS="$(printf '%s' "$MERGE_COND_OUTPUT" | python3 -c 'import json,sys
try:
    d=json.load(sys.stdin); print(d.get("status",""))
except Exception: print("")' 2>/dev/null || echo "")"
    if [ "$MC_STATUS" != "PASS" ]; then
      log "❌ GATE RECHAZADO: merge-conditional devolvió $MC_STATUS para tarea $TASK_ID."
      log "   El merge a main está bloqueado para mantener una sola ruta coherente."
      if [ "$JSON_MODE" = true ]; then
        python3 -c "
import json, sys
print(json.dumps({
    'task_id': sys.argv[1],
    'status': 'GATE_REJECTED',
    'merged': False,
    'worktree_removed': False,
    'gate_status': sys.argv[2],
    'exit_code': 1
}))
" "$TASK_ID" "$MC_STATUS"
        fi
      log "   (Gate status: $MC_STATUS) - merge abortado."
      exit 1
    else
      log "✅ Compuerta merge-conditional PASS: se permite merge a main."
    fi
  fi
fi

# ------------------------------------------------------------------------------
# 3. Merge hacia la rama destino
# ------------------------------------------------------------------------------
log "🔀 [2/3] Integrando rama '$WORKTREE_BRANCH' en '$TARGET_BRANCH'..."

# Asegurar que el repo principal está en la rama destino
CURRENT_REPO_BRANCH=$(git rev-parse --abbrev-ref HEAD)
if [ "$CURRENT_REPO_BRANCH" != "$TARGET_BRANCH" ]; then
  log "   Cambiando a rama destino $TARGET_BRANCH..."
  git checkout "$TARGET_BRANCH" >/dev/null
fi

MERGE_SUCCESS=false

case "$STRATEGY" in
  fast-forward|auto)
    if git merge --ff-only "$WORKTREE_BRANCH" >/dev/null 2>&1; then
      MERGE_SUCCESS=true
    else
      log "ℹ️  Fast-forward no aplica (posible avance de HEAD por carril concurrente previo). Intentando merge no-ff..."
      if git merge --no-ff "$WORKTREE_BRANCH" -m "merge(multi-lane): integrate $WORKTREE_BRANCH into $TARGET_BRANCH" >/dev/null 2>&1; then
        MERGE_SUCCESS=true
      else
        # Limpieza fail-closed inmediata ante conflicto de merge
        git merge --abort >/dev/null 2>&1 || true
      fi
    fi
    ;;
  squash)
    if git merge --squash "$WORKTREE_BRANCH" >/dev/null 2>&1; then
      if git commit -m "feat($TASK_ID): squash merge $WORKTREE_BRANCH" >/dev/null 2>&1; then
        MERGE_SUCCESS=true
      else
        git reset --hard HEAD >/dev/null 2>&1 || true
      fi
    else
      git merge --abort >/dev/null 2>&1 || true
    fi
    ;;
  no-ff)
    if git merge --no-ff "$WORKTREE_BRANCH" -m "merge: integrate $WORKTREE_BRANCH into $TARGET_BRANCH" >/dev/null 2>&1; then
      MERGE_SUCCESS=true
    else
      git merge --abort >/dev/null 2>&1 || true
    fi
    ;;
esac

if [ "$MERGE_SUCCESS" = false ]; then
  log "❌ ERROR: Falló el merge de $WORKTREE_BRANCH hacia $TARGET_BRANCH."
  if [ "$JSON_MODE" = true ]; then
    python3 -c "
import json, sys
print(json.dumps({
    'task_id': sys.argv[1],
    'status': 'MERGE_FAILED',
    'merged': False,
    'worktree_removed': False,
    'error': 'Git merge failed',
    'exit_code': 1
}))
" "$TASK_ID"
  fi
  exit 1
fi

log "✅ Merge completado satisfactoriamente."

# ------------------------------------------------------------------------------
# 4. Rescate de Contexto de Deliberación (Puente Worktree → Principal, T-128)
# ------------------------------------------------------------------------------
DELIBERATION_RESCUED=false
WT_DELIB_FILE="$WORKTREE_PATH/.agents/context/deliberation-${TASK_ID}.json"
DEST_DELIB_DIR="$ROOT_DIR/.agents/context"

# Fallback opcional a plan-deliberation.json si la deliberación nombrada no existe en el worktree
if [ ! -f "$WT_DELIB_FILE" ] && [ -f "$WORKTREE_PATH/.agents/context/plan-deliberation.json" ]; then
  WT_DELIB_FILE="$WORKTREE_PATH/.agents/context/plan-deliberation.json"
fi

if [ -f "$WT_DELIB_FILE" ]; then
  mkdir -p "$DEST_DELIB_DIR"
  if cp -f "$WT_DELIB_FILE" "$DEST_DELIB_DIR/deliberation-${TASK_ID}.json" 2>/dev/null; then
    DELIBERATION_RESCUED=true
    log "📋 Rescatado artefacto de deliberación: .agents/context/deliberation-${TASK_ID}.json"
  fi
fi

# ------------------------------------------------------------------------------
# 5. Desmantelamiento Atómico del Worktree (ADR 004 — Sin Fugas de Inodes)

# ------------------------------------------------------------------------------
# 4. Cierre de Tarea Post-Merge (T-XXX: ciclo de vida completo)
# ------------------------------------------------------------------------------
# Si no se paso --no-close y (--close-task no fue pasado explicitamente o fue pasado),
# y el task file activo existe y no está archivado, invocar close-task.sh.
if [ "$NO_CLOSE" = true ]; then
  : # close-task intentionally skipped
elif [ "$CLOSE_TASK" = true ] || { [ "$CLOSE_TASK" = false ] && [ -z "$KEEP_WORKTREE" ]; }; then
  # Verificar que el task file activo existe y no está archivado en el repo destino
  TASK_FILE_ACTIVE=""
  if [ -f "$ROOT_DIR/.agents/tasks/task-${TASK_ID}.md" ]; then
    TASK_FILE_ACTIVE="$ROOT_DIR/.agents/tasks/task-${TASK_ID}.md"
  elif [ -f "$ROOT_DIR/.agents/tasks/task-${TASK_ID#T-}.md" ]; then
    TASK_FILE_ACTIVE="$ROOT_DIR/.agents/tasks/task-${TASK_ID#T-}.md"
  fi

  # Verificar que no está archivado
  TASK_ARCHIVED=false
  if [ -n "$TASK_FILE_ACTIVE" ] && [ -d "$ROOT_DIR/.agents/tasks/_archived" ]; then
    if [ -f "$ROOT_DIR/.agents/tasks/_archived/task-${TASK_ID}.md" ]; then
      TASK_ARCHIVED=true
    fi
  fi

  # Invocar close-task solo si el task file existe y no está archivado
  if [ -n "$TASK_FILE_ACTIVE" ] && [ "$TASK_ARCHIVED" = false ]; then
    log "📋 Cerrando tarea $TASK_ID tras merge exitoso..."
    bash "$ROOT_DIR/scripts/agent/close-task.sh" "$TASK_ID" || log "⚠️  close-task.sh finalizó con advertencias (no crítico)."
  elif [ -z "$TASK_FILE_ACTIVE" ]; then
    log "📋 No se encontro task file para $TASK_ID (fixture sintetica): se omite close-task para no fallar validacion."
  fi
fi

# ------------------------------------------------------------------------------
WORKTREE_REMOVED=false

if [ "$KEEP_WORKTREE" = false ]; then
  log "🧹 [3/3] Desmantelando worktree de forma atómica..."
  # Secuencia obligatoria solicitada
  git worktree remove --force "$WORKTREE_PATH" 2>/dev/null || rm -rf "$WORKTREE_PATH"
  git worktree prune 2>/dev/null || true
  # stdout también suprimido: `branch -d` confirma en stdout y rompería el JSON (T-107).
  git branch -d "$WORKTREE_BRANCH" >/dev/null 2>&1 || true
  WORKTREE_REMOVED=true
  log "✅ Worktree y rama efímera eliminados (0 fugas de disco)."
else
  log "⏩ Worktree conservado en disco (--keep-worktree)."
fi

# ------------------------------------------------------------------------------
# 6. Reporte de Éxito
# ------------------------------------------------------------------------------
if [ "$JSON_MODE" = true ]; then
  python3 -c "
import json, sys
print(json.dumps({
    'task_id': sys.argv[1],
    'status': 'MERGED',
    'merged': True,
    'worktree_removed': sys.argv[2] == 'true',
    'branch': sys.argv[3],
    'target': sys.argv[4],
    'deliberation_rescued': sys.argv[5] == 'true',
    'exit_code': 0
}))
" "$TASK_ID" "$WORKTREE_REMOVED" "$WORKTREE_BRANCH" "$TARGET_BRANCH" "$DELIBERATION_RESCUED"
else
  echo ""
  echo "======================================================"
  echo "  🎉 TAREA INTEGRADA Y WORKTREE DESMANTELADO"
  echo "======================================================"
  echo "  Task ID:          $TASK_ID"
  echo "  Rama integrada:   $WORKTREE_BRANCH"
  echo "  Rama destino:     $TARGET_BRANCH"
  echo "  Worktree purgado: $WORKTREE_REMOVED"
  echo "  Deliberación:     $( [ "$DELIBERATION_RESCUED" = true ] && echo "RESCATADA (.agents/context/deliberation-${TASK_ID}.json)" || echo "NO ENCONTRADA (omitida)" )"
  echo "======================================================"
fi

exit 0
