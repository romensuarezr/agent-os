#!/usr/bin/env bash
# ==============================================================================
# promote-to-main.sh — Automatización determinista de promoción y cierre de ciclo
# ==============================================================================
# Uso:
#   bash scripts/agent/promote-to-main.sh [--source <rama>] [--target <rama>] [--push] [--json]
#
# Opciones:
#   --source <rama>   Rama origen a promover (por defecto: rama activa actual).
#   --target <rama>   Rama destino (por defecto: main).
#   --push            Sube los cambios consolidados a origin <target>.
#   --skip-tests      Omite la ejecución de tests/validate-control-plane.sh.
#   --json            Emite un digest JSON estricto en stdout (logs a stderr).
#   -h, --help        Muestra esta ayuda.
# ==============================================================================

set -euo pipefail

# Directorio base: relativo a la ubicación del script (no del repo raíz),
# para que funcione también cuando se invoca desde repos externos/fixtures
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Pre-flight: verificación determinista de dependencias
for cmd in git cat; do
  if ! command -v "$cmd" &>/dev/null; then
    echo "❌ ERROR: Dependencia requerida no encontrada: $cmd" >&2
    echo "Guía: Instala $cmd en tu sistema antes de continuar." >&2
    exit 1
  fi
done

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

# T-298 criterio 7: vuelta a main tras merge, sin reset duro sin declarar.
for _a in "$@"; do
  if [ "$_a" = "--return-to-main" ] || [ "$_a" = "--no-reset" ]; then
    python3 - "$ROOT" "$SCRIPT_DIR" <<'PYEOF'
import json, subprocess, sys
root, script_dir = sys.argv[1], sys.argv[2]
def git(*a):
    r = subprocess.run(["git","-C",root,*a],capture_output=True,text=True)
    return r.returncode, (r.stdout+r.stderr).strip()
rc, out = git("checkout","main")
if rc != 0:
    print(json.dumps({"status":"error","detail":f"checkout main falló, parada y escalada sin reset: {out[-300:]}"},ensure_ascii=False)); sys.exit(1)
rc, out = git("pull","--ff-only")
if rc != 0:
    print(json.dumps({"status":"error","detail":f"pull --ff-only falló, parada y escalada sin reset duro: {out[-300:]}"},ensure_ascii=False)); sys.exit(1)
_, head = git("rev-parse","--short","HEAD")
clasificado = None
r = subprocess.run(["bash",f"{script_dir}/close-session.sh","--root",root],capture_output=True,text=True)
try: clasificado = json.loads(r.stdout)
except Exception: pass
print(json.dumps({"status":"ok","rama":"main","head":head,"reset_duro":False,
                  "cierre":clasificado},ensure_ascii=False))
PYEOF
    exit $?
  fi
done

GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

SOURCE=""
TARGET="main"
TARGET_EXPLICIT=false
PR_EXPLICIT=false
PUSH=false
PUSH_SOURCE=false
MERGE_COMMIT=false
CREATE_PR=false
JSON_MODE=false
SKIP_TESTS=false
CREATE_RELEASE=false
DRY_RUN=false
TASK_ID=""
CLOSE_TASK=false
NO_CLOSE=false

# Nueva: flags de perfil y satélite
SATELLITES_FILE=""
PROFILE=""
DIRECT_MODE=false
FF_ONLY_MODE=false
SQUASH_MODE=false
STRATEGY_MODE=""
MERGE_CONDITIONAL=false
DECISION_GATE_APPROVED="${DECISION_GATE_APPROVED:-}"
if [ "$DECISION_GATE_APPROVED" = "1" ]; then DECISION_GATE_APPROVED=true; fi
if [ "$DECISION_GATE_APPROVED" != "true" ]; then DECISION_GATE_APPROVED=false; fi

# Modo de merge. --ff-only es el valor por defecto histórico: SOLO se relaja cuando
# el usuario pide --merge-commit explícitamente, para no romper los llamadores actuales.
MERGE_MODE="--ff-only"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --source)
      SOURCE="$2"
      shift 2
      ;;
    --target)
      TARGET="$2"
      TARGET_EXPLICIT=true
      shift 2
      ;;
    --push)
      PUSH=true
      shift
      ;;
    --push-source)
      PUSH_SOURCE=true
      shift
      ;;
    --merge-commit)
      MERGE_COMMIT=true
      shift
      ;;
    --pr)
      CREATE_PR=true
      PR_EXPLICIT=true
      shift
      ;;
    --release)
      CREATE_RELEASE=true
      shift
      ;;
    --skip-tests)
      SKIP_TESTS=true
      shift
      ;;
    --task-id)
      TASK_ID="$2"
      shift 2
      ;;
    --close-task)
      CLOSE_TASK=true
      shift
      ;;
    --no-close)
      NO_CLOSE=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --json)
      JSON_MODE=true
      shift
      ;;
    --satellites-file)
      SATELLITES_FILE="$2"
      shift 2
      ;;
    --profile)
      PROFILE="$2"
      shift 2
      ;;
    --direct)
      DIRECT_MODE=true
      shift
      ;;
    --ff-only)
      FF_ONLY_MODE=true
      shift
      ;;
    --squash)
      SQUASH_MODE=true
      shift
      ;;
    --strategy)
      STRATEGY_MODE="$2"
      shift 2
      ;;
    --decision-gate-approved)
      DECISION_GATE_APPROVED=true
      shift
      ;;
    --merge-conditional)
      MERGE_CONDITIONAL=true
      shift
      ;;
    -h|--help)
      cat <<'USAGE'
Uso: bash scripts/agent/promote-to-main.sh [flags]

  --source <rama>     Rama de tarea a promover (por defecto: la rama activa).
  --target <rama>     Rama destino (por defecto: main).

  --push              Publica la rama DESTINO (--target) en origin, después de fusionar.
                      OJO: esto NO publica la rama de tarea.

  --push-source       Publica la rama ORIGEN (--source) en origin, con tracking (-u),
                      para que el diff quede disponible en origin y sea revisable.
                      Es independiente de --push: pueden usarse juntos o por separado.

  --merge-commit      Fusiona creando un commit de merge (--no-ff) en vez de avanzar
                      en fast-forward. Por defecto el merge es --ff-only; este flag solo
                      relaja esa exigencia cuando la rama destino ya tiene commits propios.

  --pr                Abre un pull request de --source hacia --target con la CLI gh.
                      Implica publicar la rama origen en origin si no lo está ya.
                      Requiere gh instalado y autenticado (se comprueba antes de actuar).

  --task-id <ID>      Tarea implicada (para la compuerta de merge condicional).
  --merge-conditional Acepta la evidencia de merge-conditional.sh (T-283): sin
                      --decision-gate-approved, promover a main exige PASS de
                      merge-conditional para --task-id/--pr. Fail-closed sin
                      evidencia. --dry-run muestra la compuerta aplicada.

  --direct            Integración directa sin PR (gana a merge: pr del perfil).
  --ff-only           Estrategia fast-forward only (gana al perfil).
  --squash            Estrategia squash (gana al perfil).
  --strategy <modo>   Estrategia de merge: ff-only | squash | merge-commit (gana al perfil).
  --profile <p>       Perfil de integración: direct | pr-main | staging-gate | release.
  --satellites-file <ruta>
                      Ruta a satellites.yaml (por defecto, .agents/config/satellites.yaml).
  --decision-gate-approved
                      Aprueba explícitamente la Decision Gate de staging-gate
                      (o env DECISION_GATE_APPROVED=1).

                      ORDEN: el PR se crea DESPUÉS del merge local, porque para entonces
                      la rama ya está integrada en el worktree de destino.

                      NO COMBINAR CON --push. --push sube 'target' a origin tras la
                      fusión, así que el PR se abriría contra un destino que ya contiene
                      la rama origen: saldría vacío, gh lo rechaza, y el script termina
                      con código 1 pese a haber fusionado bien.

                      Revisión con PR:   --source <rama> --push-source --pr
                      Fusión directa:    --source <rama> --push

  --task-id <ID>      ID de la tarea (ej: T-055). Si se proporciona, invoca close-task.sh
                      tras merge exitoso (salvo --no-close).

  --skip-tests        Omite la suite de validación del control plane.
  --dry-run           Simula la promoción y pre-flights sin modificar working tree, refs ni origin.
  --json              Emite el resultado como JSON por stdout (los avisos van a stderr).

Ejemplo (revisión completa de una rama de tarea):
  bash scripts/agent/promote-to-main.sh --source feat/mi-tarea \
       --push-source --pr
USAGE
      exit 0
      ;;
    *)
      echo "Argumento no reconocido: $1" >&2
      exit 1
      ;;
  esac
done

# --- Perfil de integración por satélite -----------------------------------
# Resuelve con integration-profile.py cuando hay perfil declarado (satellites.yaml
# con el satélite presente) o --profile explícito. Los FLAGS EXPLÍCITOS de CLI
# SIEMPRE ganan sobre el perfil. Sin perfil declarado se conserva el comportamiento
# histórico (--ff-only, fast-forward, sin exigir PR).
INTEGRATION_PROFILE_HELPER=""
if [ -x "$SCRIPT_DIR/lib/integration-profile.py" ]; then
  INTEGRATION_PROFILE_HELPER="$SCRIPT_DIR/lib/integration-profile.py"
elif [ -f "$SCRIPT_DIR/lib/integration-profile.py" ]; then
  INTEGRATION_PROFILE_HELPER="$SCRIPT_DIR/lib/integration-profile.py"
fi

PROFILE_NAME=""
EFFECTIVE_TARGET=""
PROFILE_MERGE=""
PROFILE_STRATEGY=""
HAS_DECLARED_PROFILE="false"
DECISION_GATE_CHECKED="false"
REQUIRES_DECISION_GATE="false"

resolve_json_field() {
  # $1 = clave; lee de stdin el JSON
  python3 -c "import json,sys
try:
    data=json.load(sys.stdin)
    value=data.get('$1', '')
    print('true' if value is True else 'false' if value is False else value)
except Exception:
    print('')" 2>/dev/null || echo ""
}

PROFILE_JSON=""
if [ -n "$INTEGRATION_PROFILE_HELPER" ] && command -v python3 >/dev/null 2>&1; then
  PROFILE_ARGS=(--repo "$ROOT" --source-branch "$SOURCE" --json)
  if [ -n "$SATELLITES_FILE" ]; then
    PROFILE_ARGS+=(--satellites-file "$SATELLITES_FILE")
  fi
  if [ -n "$PROFILE" ]; then
    PROFILE_ARGS+=(--profile "$PROFILE")
  fi
  PROFILE_JSON="$(python3 "$INTEGRATION_PROFILE_HELPER" "${PROFILE_ARGS[@]}" 2>/dev/null || echo "")"
fi

if [ -n "$PROFILE_JSON" ]; then
  PROFILE_NAME="$(printf '%s' "$PROFILE_JSON" | resolve_json_field profile || echo "")"
  EFFECTIVE_TARGET="$(printf '%s' "$PROFILE_JSON" | resolve_json_field effective_target || echo "")"
  PROFILE_MERGE="$(printf '%s' "$PROFILE_JSON" | resolve_json_field merge || echo "")"
  PROFILE_STRATEGY="$(printf '%s' "$PROFILE_JSON" | resolve_json_field strategy || echo "")"
  HAS_DECLARED_PROFILE="$(printf '%s' "$PROFILE_JSON" | resolve_json_field has_declared_profile || echo "false")"
  REQUIRES_DECISION_GATE="$(printf '%s' "$PROFILE_JSON" | resolve_json_field requires_decision_gate || echo "false")"
  if [ "$PROFILE_NAME" = "release" ] && [ "$HAS_DECLARED_PROFILE" = "true" ]; then
    CREATE_RELEASE=true
  fi
  if [ "$HAS_DECLARED_PROFILE" = "true" ]; then
    if [ "$TARGET_EXPLICIT" != true ] && [ -n "$EFFECTIVE_TARGET" ]; then TARGET="$EFFECTIVE_TARGET"; fi
    if [ "$PR_EXPLICIT" != true ] && [ "$DIRECT_MODE" != true ]; then
      case "$PROFILE_MERGE" in
        pr|PR) CREATE_PR=true ;;
        direct|DIRECT) CREATE_PR=false ;;
      esac
    fi
    if [ "$MERGE_COMMIT" != true ] && [ "$FF_ONLY_MODE" != true ] && [ "$SQUASH_MODE" != true ] && [ -z "$STRATEGY_MODE" ]; then
      case "$PROFILE_STRATEGY" in
        ff-only|fast-forward) MERGE_MODE="--ff-only" ;;
        squash) MERGE_MODE="--squash" ;;
        merge-commit) MERGE_MODE="--no-ff" ;;
      esac
    fi
  fi
fi

# Estrategias explícitas ganan siempre (antes del default histórico ff-only).
if [ "$MERGE_COMMIT" = true ]; then
  MERGE_MODE="--no-ff"
fi
if [ "$FF_ONLY_MODE" = true ]; then
  MERGE_MODE="--ff-only"
fi
if [ "$SQUASH_MODE" = true ]; then
  MERGE_MODE="--squash"
fi
if [ -n "$STRATEGY_MODE" ]; then
  case "$STRATEGY_MODE" in
    ff-only|fast-forward) MERGE_MODE="--ff-only" ;;
    squash) MERGE_MODE="--squash" ;;
    merge-commit) MERGE_MODE="--no-ff" ;;
    *) echo "ERROR: estrategia no soportada: $STRATEGY_MODE (usa ff-only|squash|merge-commit)" >&2; exit 1 ;;
  esac
  if [ "$STRATEGY_MODE" = "merge-commit" ]; then MERGE_COMMIT=true; fi
fi

# Compuerta merge condicional (T-283, precedencia §11.1 sobre §8.2): promover
# a main SIN --decision-gate-approved exige evidencia PASS de
# merge-conditional.sh para la tarea/PR implicado. staging-gate conserva su
# --decision-gate-approved obligatorio igual que hasta ahora.
PROMOTE_GATE="decision-gate-approved"
if [ "$TARGET" = "main" ] && [ "$DECISION_GATE_APPROVED" != true ]; then
  # Cuando target es main y no hay decision-gate-approved explícito, eximir solo
  # staging-gate (su --decision-gate-approved sigue vigente); para todos los demás
  # casos (pr-main, direct, release) eximir merge-conditional vía --pr con --task-id.
  if [ "$PROFILE_NAME" = "staging-gate" ]; then
    # staging-gate conserva su --decision-gate-approved obligatorio.
    # Si no está aprobado, error (fallo existente).
    if [ "$DECISION_GATE_APPROVED" != true ]; then
      echo "ERROR: staging-gate exige --decision-gate-approved (o DECISION_GATE_APPROVED=1) para promover main." >&2
      echo "  profile=${PROFILE_NAME} task_id=${TASK_ID:-<sin-id>}" >&2
      exit 1
    fi
  else
    # No es staging-gate: exigir --merge-conditional con --pr --task-id
    if [ "$MERGE_CONDITIONAL" != true ]; then
      echo "ERROR: promover a main sin --decision-gate-approved exige --merge-conditional con veredicto PASS de merge-conditional.sh (para --task-id/--pr). Abortar fail-closed." >&2
      echo "  target=${TARGET} gate=decision-gate-or-merge-conditional task_id=${TASK_ID:-<sin-id>}" >&2
      exit 1
    fi
    MC_BIN="$SCRIPT_DIR/merge-conditional.sh"
    if [ ! -f "$MC_BIN" ] || [ -z "$TASK_ID" ]; then
      echo "ERROR: --merge-conditional exige scripts/agent/merge-conditional.sh y --task-id. Abortar fail-closed." >&2
      exit 1
    fi
    PROMOTE_GATE="merge-conditional"
    if [ "$DRY_RUN" != true ]; then
      MC_OUT="$(bash "$MC_BIN" --task-id "$TASK_ID" --pr --json 2>/dev/null || true)"
      MC_STATUS="$(printf '%s' "$MC_OUT" | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("status",""))
except Exception: print("")' 2>/dev/null || echo "")"
      if [ "$MC_STATUS" != "PASS" ]; then
        echo "ERROR: merge-conditional no acredita PASS para ${TASK_ID} (status=${MC_STATUS:-sin-evidencia}). Abortar fail-closed y escalar a humano (§11.1)." >&2
        exit 1
      fi
      echo "[promote] compuerta aplicada: merge-conditional PASS para ${TASK_ID}" >&2
    fi
  fi
fi
if [ "$DRY_RUN" = true ]; then
  echo "[dry-run] compuerta aplicada: ${PROMOTE_GATE} target=${TARGET} task_id=${TASK_ID:-<sin-id>}" >&2
fi

# Compuerta staging-gate: segunda promoción staging -> target exige aprobación.
if [ "$HAS_DECLARED_PROFILE" = "true" ] && [ "$PROFILE_NAME" = "staging-gate" ] && [ "$REQUIRES_DECISION_GATE" = "true" ]; then
  DECISION_GATE_CHECKED=true
  if [ "$DECISION_GATE_APPROVED" != true ]; then
    echo "ERROR: staging-gate exige --decision-gate-approved (o DECISION_GATE_APPROVED=1) para promover staging -> ${TARGET}. Abortar fail-closed." >&2
    echo "  profile=${PROFILE_NAME} effective_target=${EFFECTIVE_TARGET} decision_gate_checked=true" >&2
    exit 1
  fi
fi

MERGE_VIA="direct"
if [ "$CREATE_PR" = true ]; then MERGE_VIA="pr"; fi
STRATEGY_NAME="$MERGE_MODE"
case "$MERGE_MODE" in
  --ff-only) STRATEGY_NAME="ff-only" ;;
  --squash) STRATEGY_NAME="squash" ;;
  --no-ff) STRATEGY_NAME="merge-commit" ;;
esac

# Resolver rama origen por defecto si no se especificó
if [ -z "$SOURCE" ]; then
  SOURCE="$(git branch --show-current 2>/dev/null || git rev-parse --short HEAD)"
fi

log() {
  if [ "$JSON_MODE" = true ]; then
    echo -e "$*" >&2
  else
    echo -e "$*"
  fi
}

err() {
  echo -e "$*" >&2
}

emit_json() {
  local status="$1"
  local merged="$2"
  local pushed="$3"
  local commit_sha="$4"
  local target_wt="$5"
  local msg="$6"
  local code="$7"
  local push_source="${8:-false}"
  local pr_url="${9:-\"\"}"

  cat <<EOF
{
  "status": "$status",
  "source": "$SOURCE",
  "target": "$TARGET",
  "dry_run": $DRY_RUN,
  "merged": $merged,
  "pushed": $pushed,
  "pushed_source": $push_source,
  "pr_url": $pr_url,
  "commit": "$commit_sha",
  "target_worktree": "$target_wt",
  "profile": "${PROFILE_NAME:-}",
  "effective_target": "${EFFECTIVE_TARGET:-$TARGET}",
  "merge_via": "${MERGE_VIA:-direct}",
  "strategy": "${STRATEGY_NAME:-ff-only}",
  "decision_gate_checked": ${DECISION_GATE_CHECKED:-false},
  "merge_mode": "$MERGE_MODE",
  "message": "$msg",
  "exit_code": $code
}
EOF
}

# Pre-flight de --pr: si falta gh o la autenticación, se aborta ANTES de publicar
# o fusionar nada. Nunca dejamos la rama a medio camino por una dependencia ausente.
# OJO: en --dry-run NO se ejecuta este pre-flight (línea ~617 sale antes en modo
# simulación): un dry-run no toca red ni requiere auth, y exigir gh aquí rompía
# cualquier simulación en entornos sin credenciales (CI) antes de simular.
PR_URL=""
if [ "$CREATE_PR" = true ] && [ "$DRY_RUN" != true ]; then
  if ! command -v gh >/dev/null 2>&1; then
    err "${RED}❌ ERROR: se pidió --pr pero la CLI 'gh' no está instalada.${NC}"
    err "  Instálala (https://cli.github.com) o quita --pr para promover en local."
    exit 1
  fi
  if ! gh auth status >/dev/null 2>&1; then
    err "${RED}❌ ERROR: se pidió --pr pero 'gh' no está autenticado.${NC}"
    err "  Ejecuta 'gh auth login' o exporta GITHUB_TOKEN. No se ha tocado nada."
    exit 1
  fi
  log "  ℹ️  Pre-flight de 'gh' superado."
fi

log "${BLUE}======================================================${NC}"
log "${BLUE}  PROMOCIÓN DETERMINISTA: ${SOURCE} ➔ ${TARGET}${NC}"
log "${BLUE}======================================================${NC}"

# Publica una ref en origin y VERIFICA que llegó a existir allí.
# No se limita a confiar en el código de salida de git push: un push puede reportar éxito
# y aun así la ref no existir (proxy, credenciales parciales, remoto mal definido).
#   $1 = directorio del worktree ("" para el actual)
#   $2 = ref a publicar
#   $3 = "upstream" para usar -u, o cadena vacía
push_ref() {
  local dir="$1" ref="$2" upstream="$3"
  if [ -n "$dir" ]; then
    git -C "$dir" push $upstream origin "$ref"
  else
    git push $upstream origin "$ref"
  fi
  local rc=$?
  if [ $rc -ne 0 ]; then
    err "${RED}❌ ERROR: 'git push origin ${ref}' falló (código ${rc}).${NC}"
    return 1
  fi
  # Post-condición: la ref debe existir en el remoto, no solo haberlo pedido.
  if ! git ls-remote --exit-code origin "refs/heads/${ref}" >/dev/null 2>&1; then
    err "${RED}❌ ERROR: el push de '${ref}' reportó éxito pero la ref NO existe en origin.${NC}"
    err "  Revisa el remoto: git remote -v / git ls-remote --heads origin"
    return 1
  fi
  return 0
}

# Crea el PR y verifica que la URL devuelta es una URL real.
create_pr() {
  if ! command -v gh >/dev/null 2>&1; then
    err "${RED}❌ ERROR: se pidió --pr pero la CLI 'gh' no está instalada.${NC}"
    err "  Instálala (https://cli.github.com) o quita --pr para promover en local."
    return 1
  fi
  if ! gh auth status >/dev/null 2>&1; then
    err "${RED}❌ ERROR: se pidió --pr pero 'gh' no está autenticado.${NC}"
    err "  Ejecuta 'gh auth login' o usa GITHUB_TOKEN en el entorno. No se ha tocado nada."
    return 1
  fi
  local url
  if ! url="$(gh pr create --base "$TARGET" --head "$SOURCE" \
                  --title "Promoción: ${SOURCE} ➔ ${TARGET}" \
                  --body "Promovido con scripts/agent/promote-to-main.sh" 2>&1)"; then
    err "${RED}❌ ERROR: 'gh pr create' falló:${NC}"
    err "$url"
    if printf '%s' "$url" | grep -qiE "no commits between|already exists"; then
      err "  Causa probable: '${SOURCE}' no tiene commits propios frente a '${TARGET}'."
      if [ "$PUSH" = true ]; then
        err "  Causa más probable: --push ya subió '${TARGET}' con el trabajo integrado,"
        err "  así que el PR saldría vacío. Revisa si --push es lo que querías."
      fi
      err "  También puede ser que ya exista un PR abierto: gh pr list"
    fi
    return 1
  fi
  url="$(printf '%s' "$url" | grep -oE 'https://[^[:space:]]+' | tail -1)"
  if [ -z "$url" ]; then
    err "${RED}❌ ERROR: 'gh pr create' terminó sin devolver una URL utilizable.${NC}"
    err "$url"
    return 1
  fi
  PR_URL="$url"
  return 0
}

# 1. Comprobar que el working tree actual está limpio
log "🔍 [1/4] Verificando estado del working tree actual..."
DIRTY_FILES="$(git status --porcelain 2>/dev/null || true)"
if [ -n "$DIRTY_FILES" ]; then
  err "${RED}❌ ERROR: El working tree actual contiene archivos modificados o sin trackear:${NC}"
  err "$DIRTY_FILES"
  if [ "$JSON_MODE" = true ]; then
    emit_json "FAIL" false false "" "" "Working tree actual sucio" 1
  fi
  exit 1
fi
log "  ✅ Working tree actual limpio."

# 2. Localizar worktree donde target esté activo (si aplica)
log "🔍 [2/4] Resolviendo destino en topología de worktrees..."
find_target_worktree() {
  local target_ref="refs/heads/$1"
  local current_wt=""
  while IFS= read -r line; do
    if [[ "$line" =~ ^worktree[[:space:]]+(.*)$ ]]; then
      current_wt="${BASH_REMATCH[1]}"
    elif [[ "$line" =~ ^branch[[:space:]]+(.*)$ ]]; then
      if [ "${BASH_REMATCH[1]}" = "$target_ref" ]; then
        echo "$current_wt"
        return 0
      fi
    fi
  done < <(git worktree list --porcelain)
  return 1
}

TARGET_WT="$(find_target_worktree "$TARGET" || true)"

if [ -n "$TARGET_WT" ]; then
  log "  ℹ️  Rama '${TARGET}' detectada en worktree: ${TARGET_WT}"
  # Validar que TARGET_WT no tenga cambios sin commitear
  TARGET_DIRTY="$(git -C "$TARGET_WT" status --porcelain 2>/dev/null || true)"
  if [ -n "$TARGET_DIRTY" ]; then
    err "${RED}❌ ERROR: El worktree destino (${TARGET_WT}) contiene cambios pendientes:${NC}"
    err "$TARGET_DIRTY"
    if [ "$JSON_MODE" = true ]; then
      emit_json "FAIL" false false "" "$TARGET_WT" "Worktree destino sucio" 1
    fi
    exit 1
  fi
else
  log "  ℹ️  Rama '${TARGET}' no está en uso por ningún otro worktree."
fi

# 3. Comprobar que target puede avanzar fast-forward a source
if git rev-parse --verify "refs/heads/$TARGET" >/dev/null 2>&1; then
  if [ "$MERGE_MODE" = "--ff-only" ]; then
    if ! git merge-base --is-ancestor "$TARGET" "$SOURCE" 2>/dev/null; then
      err "${RED}❌ ERROR: '${TARGET}' no es ancestro de '${SOURCE}'. Se requiere rebase antes de --ff-only, o usa --merge-commit.${NC}"
      if [ "$JSON_MODE" = true ]; then
        emit_json "FAIL" false false "" "$TARGET_WT" "Requiere rebase, target no es ancestro" 1
      fi
      exit 1
    fi
    log "  ✅ Verificación fast-forward superada (${TARGET} es ancestro de ${SOURCE})."
  else
    log "  ℹ️  Modo --merge-commit: no se exige que ${TARGET} sea ancestro de ${SOURCE}."
  fi
fi

# 4. Ejecutar tests del control plane (si existen)
if [ "$SKIP_TESTS" = false ]; then
  if [ -f "$ROOT/tests/validate-control-plane.sh" ]; then
    log "🔍 [3/4] Ejecutando suite de validación determinista del Control Plane..."
    if ! bash "$ROOT/tests/validate-control-plane.sh" >&2; then
      err "${RED}❌ ERROR: Fallaron las pruebas del Control Plane. Promoción abortada.${NC}"
      if [ "$JSON_MODE" = true ]; then
        emit_json "FAIL" false false "" "$TARGET_WT" "Pruebas del control plane fallidas" 1
      fi
      exit 1
    fi
    log "  ✅ Control Plane 100% verificado."
  fi
else
  log "⚠️  [3/4] Tests omitidos por flag --skip-tests."
fi

# Publicar la rama ORIGEN (--push-source) ANTES de fusionar, por dos razones:
#   a) --pr la necesita en el remoto para poder abrir el PR.
#   b) Si la publicación falla, abortamos sin haber tocado TARGET. Publicar antes
#      deja, en el peor caso, la rama visible para revisión pero sin fusionar, que
#      es un estado recuperable; fusionar antes dejaría main modificado sin que
#      exista el diff en origin, que es el estado a medias que esta tarea prohíbe.
if [ "$PUSH_SOURCE" = true ] || [ "$CREATE_PR" = true ]; then
  if [ "$DRY_RUN" = true ]; then
    log "  ℹ️  [DRY-RUN] Simulación: omitiendo publicación remota de '${SOURCE}'."
  else
    if [ "$PUSH_SOURCE" = false ]; then
      log "  ℹ️  --pr implica publicar la rama origen en origin."
    fi
    log "  📤 Publicando la rama ORIGEN '${SOURCE}' en origin (con tracking)..."
    if push_ref "" "$SOURCE" "-u"; then
      PUSH_SOURCE=true
      log "  ✅ Rama '${SOURCE}' publicada y verificada en origin."
    else
      err "${RED}❌ ERROR: no se pudo publicar '${SOURCE}' en origin.${NC}"
      exit 1
    fi
  fi
fi

if [ "$DRY_RUN" = true ]; then
  SIMULATED_COMMIT="$(git rev-parse "$SOURCE" 2>/dev/null || echo "simulated")"
  log "  ℹ️  [DRY-RUN] Simulación superada: '${SOURCE}' es apta para promoverse hacia '${TARGET}' (${MERGE_MODE}) sin mutación de refs ni working tree."
  log "  [DRY-RUN] profile=${PROFILE_NAME:-} effective_target=${EFFECTIVE_TARGET:-$TARGET} merge_via=${MERGE_VIA:-direct} strategy=${STRATEGY_NAME:-ff-only} decision_gate_checked=${DECISION_GATE_CHECKED:-false} target=$TARGET"
  if [ "$JSON_MODE" = true ]; then
    emit_json "OK" false false "$SIMULATED_COMMIT" "${TARGET_WT:-}" "Simulacion dry-run exitosa" 0 "$PUSH_SOURCE" "$PR_URL"
  fi
  exit 0
fi

# 5. Ejecutar merge
log "🚀 [4/4] Ejecutando consolidación fast-forward en '${TARGET}'..."
MERGED_COMMIT=""

if [ -n "$TARGET_WT" ]; then
  # En modo --json, stdout es exclusivo del JSON. La redirección va literal: meter
  # ">&2" en una variable NO funciona, porque bash no reparsea el resultado de una
  # expansión como operador de redirección y git lo acabaría leyendo como una ref.
  if [ "$JSON_MODE" = true ]; then
    git -C "$TARGET_WT" merge "$MERGE_MODE" "$SOURCE" >&2
  else
    git -C "$TARGET_WT" merge "$MERGE_MODE" "$SOURCE"
  fi
  MERGED_COMMIT="$(git -C "$TARGET_WT" rev-parse HEAD)"
  log "  ✅ Consolidado en ${TARGET_WT} -> ${MERGED_COMMIT} (${MERGE_MODE})"


  # Close-task post-merge integration (T-XXX: ciclo de vida completo)
  if [ "$DRY_RUN" != true ] && { [ "$CLOSE_TASK" = true ] || [ "$NO_CLOSE" != true ]; }; then
    TASK_FILE_ACTIVE=""
    if [ -f "$ROOT/.agents/tasks/task-${TASK_ID}.md" ]; then
      TASK_FILE_ACTIVE="$ROOT/.agents/tasks/task-${TASK_ID}.md"
    elif [ -f "$ROOT/.agents/tasks/task-${TASK_ID#T-}.md" ]; then
      TASK_FILE_ACTIVE="$ROOT/.agents/tasks/task-${TASK_ID#T-}.md"
    fi
    TASK_ARCHIVED=false
    if [ -n "$TASK_FILE_ACTIVE" ] && [ -d "$ROOT/.agents/tasks/_archived" ]; then
      if [ -f "$ROOT/.agents/tasks/_archived/task-${TASK_ID}.md" ] || [ -f "$ROOT/.agents/tasks/_archived/task-${TASK_ID#T-}.md" ]; then
        TASK_ARCHIVED=true
      fi
    fi
    if [ -n "$TASK_FILE_ACTIVE" ] && [ "$TASK_ARCHIVED" = false ]; then
      log "  📋 Cerrando tarea $TASK_ID tras merge exitoso..."
      bash "$ROOT/scripts/agent/close-task.sh" "$TASK_ID" || log "  ⚠️  close-task.sh finalizó con advertencias"
    elif [ -z "$TASK_FILE_ACTIVE" ]; then
      log "  📋 No se encontró task file para $TASK_ID (fixture): se omite close-task"
    fi
  fi

  if [ "$PUSH" = true ]; then
    log "  📤 Empujando la rama DESTINO '${TARGET}' hacia 'origin' desde ${TARGET_WT}..."
    push_ref "$TARGET_WT" "$TARGET" "" || exit 1
    log "  ✅ Push de '${TARGET}' verificado en origin."
  fi
else
  ORIGINAL_BRANCH="$(git branch --show-current 2>/dev/null || true)"
  if [ "$JSON_MODE" = true ]; then git checkout "$TARGET" >&2; else git checkout "$TARGET"; fi
  if [ "$JSON_MODE" = true ]; then
    git merge "$MERGE_MODE" "$SOURCE" >&2
  else
    git merge "$MERGE_MODE" "$SOURCE"
  fi
  MERGED_COMMIT="$(git rev-parse HEAD)"
  log "  ✅ Consolidado en ${TARGET} -> ${MERGED_COMMIT} (${MERGE_MODE})"

  if [ "$PUSH" = true ]; then
    log "  📤 Empujando la rama DESTINO '${TARGET}' hacia 'origin'..."
    push_ref "" "$TARGET" "" || exit 1
    log "  ✅ Push de '${TARGET}' verificado en origin."
  fi

  if [ -n "$ORIGINAL_BRANCH" ] && [ "$ORIGINAL_BRANCH" != "$TARGET" ]; then
    if [ "$JSON_MODE" = true ]; then git checkout "$ORIGINAL_BRANCH" >&2; else git checkout "$ORIGINAL_BRANCH"; fi
    log "  ↩️  Restaurada rama activa: ${ORIGINAL_BRANCH}"
  fi
fi

# 7. Pull request (--pr)
if [ "$CREATE_PR" = true ]; then
  log "  🔀 Abriendo pull request '${SOURCE}' ➔ '${TARGET}'..."
  if ! create_pr; then
    exit 1
  fi
  log "  ✅ PR creado: ${PR_URL}"
fi

# 8. GitHub Release (--release)
RELEASE_URL=""
if [ "$CREATE_RELEASE" = true ]; then
  log "  📦 Generando GitHub Release oficial..."
  REL_VER=""
  if [ -f "$ROOT/VERSION" ]; then
    REL_VER="$(tr -d '[:space:]' < "$ROOT/VERSION" 2>/dev/null || true)"
  fi
  if [ -z "$REL_VER" ] && [ -f "$ROOT/changelog.md" ]; then
    REL_VER="$(grep -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "$ROOT/changelog.md" 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi

  if [ -z "$REL_VER" ]; then
    log "  ⚠️  No se pudo determinar la versión semver (VERSION o changelog.md ausentes). Creación de release omitida."
  else
    TAG_NAME="v${REL_VER#v}"
    NOTES_TMP=$(mktemp)
    if [ -f "$ROOT/changelog.md" ]; then
      awk -v ver="$REL_VER" '
        $0 ~ "^## \\[" ver "\\]" { capture=1; next }
        capture && /^## \[/ { capture=0 }
        capture { print }
      ' "$ROOT/changelog.md" > "$NOTES_TMP"
    fi

    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
      if gh release view "$TAG_NAME" >/dev/null 2>&1; then
        log "  ℹ️  La release $TAG_NAME ya existe en GitHub."
        RELEASE_URL="$(gh release view "$TAG_NAME" --json url -q .url 2>/dev/null || true)"
      else
        # T-293: release solo sobre el SHA pusheado en origin/main.
        # shellcheck source=scripts/agent/lib/release-notes.sh
        source "$SCRIPT_DIR/lib/release-notes.sh"
        TARGET_SHA=$(release_target_sha "$ROOT") || TARGET_SHA=""
        if [ -z "$TARGET_SHA" ]; then
          log "  ⚠️  Release $TAG_NAME bloqueada: HEAD no está en origin/main."
        elif [ -s "$NOTES_TMP" ]; then
          RELEASE_URL="$(gh release create "$TAG_NAME" --target "$TARGET_SHA" --title "$TAG_NAME" --notes-file "$NOTES_TMP" 2>/dev/null || true)"
        else
          RELEASE_URL="$(gh release create "$TAG_NAME" --target "$TARGET_SHA" --title "$TAG_NAME" --generate-notes 2>/dev/null || true)"
        fi
        log "  ✅ Release publicada en GitHub: ${RELEASE_URL:-$TAG_NAME}"
      fi
    else
      log "  ⚠️  gh CLI no está autenticado o disponible en este entorno. Creación de release en GitHub degradada de forma segura (fail-soft)."
    fi
    rm -f "$NOTES_TMP"
  fi
fi

# Post-condición del merge: el commit de la rama origen tiene que quedar ANCESTRO del
# destino. Es la comprobación que faltaba en el script original: si el merge falló,
# aquí se detecta, en lugar de imprimir "PROMOCIÓN COMPLETADA".
if ! git merge-base --is-ancestor "$SOURCE" "$TARGET" 2>/dev/null; then
  err "${RED}❌ ERROR: la fusión no dejó '${SOURCE}' como ancestro de '${TARGET}'.${NC}"
  err "  El merge pudo no haberse aplicado. Revisa: git log --oneline ${TARGET}"
  if [ "$JSON_MODE" = true ]; then
    emit_json "FAIL" false "$PUSH" "" "$TARGET_WT" "El merge no dejó source ancestro de target" 1 "$PUSH_SOURCE" "${PR_URL:-}"
  fi
  exit 1
fi
log "  ✅ Post-condición verificada: '${SOURCE}' es ancestro de '${TARGET}'."

log ""
log "${GREEN}======================================================${NC}"
log "${GREEN}  ✅ PROMOCIÓN COMPLETADA EXITOSAMENTE               ${NC}"
log "${GREEN}  Rama:   ${TARGET}                                   ${NC}"
log "${GREEN}  Commit: ${MERGED_COMMIT}                            ${NC}"
log "${GREEN}  Merge:  ${MERGE_MODE}                                ${NC}"
log "${GREEN}  Push destino (--push):       ${PUSH}                ${NC}"
log "${GREEN}  Push origen (--push-source): ${PUSH_SOURCE}         ${NC}"
if [ "$CREATE_PR" = true ]; then
  log "${GREEN}  PR: ${PR_URL}${NC}"
fi
log "${GREEN}======================================================${NC}"

if [ "$JSON_MODE" = true ]; then
  emit_json "PASS" true "$PUSH" "$MERGED_COMMIT" "$TARGET_WT" "Promoción completada exitosamente" 0 "$PUSH_SOURCE" "${PR_URL:-}"
fi

exit 0
