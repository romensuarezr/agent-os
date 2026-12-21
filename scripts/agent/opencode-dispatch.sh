#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Configuración de rutas y valores por defecto
INVENTORY_FILE=${INVENTORY_FILE:-$REPO_ROOT/.agents/config/model-inventory.yaml}
DENYLIST_FILE=${DENYLIST_FILE:-$REPO_ROOT/.agents/config/model-denylist.yaml}
MAX_AGE_DAYS=${MAX_AGE_DAYS:-7}
TIMEOUT=${TIMEOUT:-300}
HEARTBEAT_SECONDS="${HEARTBEAT_SECONDS:-180}"
MAX_ATTEMPTS=${MAX_ATTEMPTS:-3}
MAX_FALLBACKS=${MAX_FALLBACKS:-3}
LOG_DIR=${LOG_DIR:-/tmp/opencode-dispatch}
AUTO_FALLBACK=${AUTO_FALLBACK:-false}
SKILL_NAME=""
ALLOWLIST_ARG=""
CONTEXT_FILES=()
DENYLIST_EXPLICIT=false
DENYLIST_BASE_TMP=""
REASON_ARG=""
OPENDISPATCH_LANE="${AGENT_OS_LANE:-${LANE:-coder}}"

# Guardia de binarios sustituibles (T-280): solo se honra *_BIN bajo
# AGENT_OS_TEST_MODE=1 o si la ruta resuelta vive bajo tests/ (del worktree
# o del repo). Fuera de tests se usa el script del repo y se deja constancia.
resolve_guarded_bin() {
    local _requested="${1:-}" _default="${2:-}"
    if [ -z "$_requested" ]; then printf '%s' "$_default"; return 0; fi
    if [ "${AGENT_OS_TEST_MODE:-}" = "1" ]; then printf '%s' "$_requested"; return 0; fi
    local _cand="$_requested"
    case "$_cand" in /*) ;; *) _cand="$PWD/$_requested" ;; esac
    case "$_cand" in
        */tests/*) printf '%s' "$_requested"; return 0 ;;
    esac
    echo "[guard] Binario solicitado '$_requested' ignorado fuera de tests (sin AGENT_OS_TEST_MODE=1 ni ruta bajo tests/); usando el script del repo: $_default" >&2
    printf '%s' "$_default"
}

# Función Python para validar modelo (reemplaza la función validate_model anterior)
validate_model() {
    python3 - "$INVENTORY_FILE" "$DENYLIST_FILE" "$MODEL" "$MAX_AGE_DAYS" << 'PYEOF'
import sys
import json
import yaml
from datetime import datetime, timezone

# Recibir argumentos desde sys.argv
args = sys.argv[1:]
if len(args) != 4:
    print(json.dumps({"status": "ERROR", "exit_code": 1}), file=sys.stderr)
    sys.exit(1)

inventory_file, denylist_file, model, max_age_days = args

try:
    max_age_days = float(max_age_days)
except ValueError:
    print(json.dumps({"status": "ERROR", "exit_code": 1}), file=sys.stderr)
    sys.exit(1)

# Verificar si el inventario existe
try:
    with open(inventory_file, 'r') as f:
        inventory = yaml.safe_load(f)
except FileNotFoundError:
    print(json.dumps({"status": "INVENTORY_STALE", "exit_code": 20}))
    sys.exit(20)
except Exception:
    print(json.dumps({"status": "INVENTORY_STALE", "exit_code": 20}))
    sys.exit(20)

# Verificar generated_at y edad del inventario
if 'generated_at' not in inventory or inventory['generated_at'] is None:
    print(json.dumps({"status": "INVENTORY_STALE", "exit_code": 20}))
    sys.exit(20)

# Parsear generated_at (soporta ISO con o sin Z, y naive asume UTC)
def parse_iso(dt_str):
    dt_str = dt_str.rstrip('Z')
    if '+' in dt_str or ('-' in dt_str[10:]):
        return datetime.fromisoformat(dt_str)
    else:
        return datetime.fromisoformat(dt_str).replace(tzinfo=timezone.utc)

generated_at_str = inventory['generated_at']
try:
    generated_at = parse_iso(generated_at_str)
except Exception:
    print(json.dumps({"status": "INVENTORY_STALE", "exit_code": 20}))
    sys.exit(20)

now_utc = datetime.now(timezone.utc)
age_days = (now_utc - generated_at).total_seconds() / 86400.0

if age_days >= max_age_days:
    print(json.dumps({"status": "INVENTORY_STALE", "exit_code": 20}))
    sys.exit(20)

# Parsear modelo
if '/' not in model:
    print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
    sys.exit(22)

provider, model_id = model.split('/', 1)

# Cargar denylist
try:
    with open(denylist_file, 'r') as f:
        denylist = yaml.safe_load(f)
except FileNotFoundError:
    denylist = {}

# Verificar denylist
excluded = denylist.get('excluded', []) if denylist else []
if isinstance(excluded, list):
    for entry in excluded:
        if isinstance(entry, dict) and entry.get('id') == model:
            print(json.dumps({"status": "MODEL_DENYLISTED", "exit_code": 21}))
            sys.exit(21)
        elif isinstance(entry, str) and entry == model:
            print(json.dumps({"status": "MODEL_DENYLISTED", "exit_code": 21}))
            sys.exit(21)

# Buscar modelo en inventario
if provider not in inventory.get('providers', {}):
    print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
    sys.exit(22)

provider_models = inventory['providers'][provider].get('models', [])
if not isinstance(provider_models, list):
    print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
    sys.exit(22)

found = False
for entry in provider_models:
    if isinstance(entry, dict) and entry.get('id') == model_id:
        found = True
        probe = entry.get('probe')
        if probe is None:
            print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
            sys.exit(22)
        if probe.get('status') != 'tool_ok':
            print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
            sys.exit(22)
        probe_date_str = probe.get('date')
        if not probe_date_str:
            print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
            sys.exit(22)
        try:
            probe_dt = parse_iso(probe_date_str)
        except Exception:
            print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
            sys.exit(22)
        probe_age_days = (now_utc - probe_dt).total_seconds() / 86400.0
        if probe_age_days >= max_age_days:
            print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
            sys.exit(22)
        break

if not found:
    print(json.dumps({"status": "MODEL_NOT_ALLOWED", "exit_code": 22}))
    sys.exit(22)

# Todo bien
sys.exit(0)
PYEOF
}

# Función Python para listar candidatos de fallback (modelos tool_ok frescos no en denylist)
list_fallback_candidates() {
    python3 - "$INVENTORY_FILE" "$DENYLIST_FILE" "$MAX_AGE_DAYS" "$MODEL" << 'PYEOF'
import sys
import json
import yaml
from datetime import datetime, timezone

args = sys.argv[1:]
if len(args) != 4:
    print(json.dumps({"status": "ERROR", "exit_code": 1}), file=sys.stderr)
    sys.exit(1)

inventory_file, denylist_file, max_age_days, requested_model = args

try:
    max_age_days = float(max_age_days)
except ValueError:
    print(json.dumps({"status": "ERROR", "exit_code": 1}), file=sys.stderr)
    sys.exit(1)

def parse_iso(dt_str):
    dt_str = dt_str.rstrip('Z')
    if '+' in dt_str or ('-' in dt_str[10:]):
        return datetime.fromisoformat(dt_str)
    else:
        return datetime.fromisoformat(dt_str).replace(tzinfo=timezone.utc)

# Cargar inventario
try:
    with open(inventory_file, 'r') as f:
        inventory = yaml.safe_load(f)
except Exception:
    print(json.dumps({"candidates": []}))
    sys.exit(0)

# Verificar generated_at y edad del inventario
if 'generated_at' not in inventory or inventory['generated_at'] is None:
    print(json.dumps({"candidates": []}))
    sys.exit(0)

generated_at_str = inventory['generated_at']
try:
    generated_at = parse_iso(generated_at_str)
except Exception:
    print(json.dumps({"candidates": []}))
    sys.exit(0)

now_utc = datetime.now(timezone.utc)
age_days = (now_utc - generated_at).total_seconds() / 86400.0

if age_days >= max_age_days:
    print(json.dumps({"candidates": []}))
    sys.exit(0)

# Cargar denylist
try:
    with open(denylist_file, 'r') as f:
        denylist = yaml.safe_load(f)
except Exception:
    denylist = {}

excluded = denylist.get('excluded', []) if denylist else []

def is_excluded(model_str):
    if isinstance(excluded, list):
        for entry in excluded:
            if isinstance(entry, dict) and entry.get('id') == model_str:
                return True
            elif isinstance(entry, str) and entry == model_str:
                return True
    return False

# Recopilar candidatos
candidates = []
seen = set()

# Poner primero el modelo solicitado si es válido y no excluido
if '/' in requested_model and not is_excluded(requested_model):
    provider, model_id = requested_model.split('/', 1)
    if provider in inventory.get('providers', {}):
        provider_models = inventory['providers'][provider].get('models', [])
        for entry in provider_models:
            if isinstance(entry, dict) and entry.get('id') == model_id:
                probe = entry.get('probe')
                if probe and probe.get('status') == 'tool_ok':
                    probe_date_str = probe.get('date')
                    if probe_date_str:
                        try:
                            probe_dt = parse_iso(probe_date_str)
                            probe_age_days = (now_utc - probe_dt).total_seconds() / 86400.0
                            if probe_age_days < max_age_days:
                                candidates.append(requested_model)
                                seen.add(requested_model)
                        except Exception:
                            pass
                break

# Añadir resto de modelos tool_ok frescos no excluidos
for provider_name, provider_data in inventory.get('providers', {}).items():
    provider_models = provider_data.get('models', [])
    for entry in provider_models:
        if isinstance(entry, dict):
            model_id = entry.get('id')
            if not model_id:
                continue
            model_str = f"{provider_name}/{model_id}"
            if model_str in seen or is_excluded(model_str):
                continue
            probe = entry.get('probe')
            if not probe or probe.get('status') != 'tool_ok':
                continue
            probe_date_str = probe.get('date')
            if not probe_date_str:
                continue
            try:
                probe_dt = parse_iso(probe_date_str)
                probe_age_days = (now_utc - probe_dt).total_seconds() / 86400.0
                if probe_age_days < max_age_days:
                    candidates.append(model_str)
                    seen.add(model_str)
            except Exception:
                pass

# Imprimir uno por línea (para array bash)
for c in candidates:
    print(c)
PYEOF
}

# Detector de errores upstream (timeout, 429, rate limit, etc.)
is_upstream_error() {
    local exit_code="$1"
    local log_file="$2"
    
    # Timeout (124) es siempre error upstream
    if [[ "$exit_code" == "124" ]]; then
        return 0
    fi
    
    # Buscar patrones en el log (case-insensitive)
    if [[ -f "$log_file" ]]; then
        if grep -qiE 'paused by provider free limits|empty_completion|upstream stalled|429|rate limit|free usage limit reached|Too Many Requests' "$log_file" 2>/dev/null; then
            return 0
        fi
    fi
    
    return 1
}

# Parseo de argumentos
while [[ $# -gt 0 ]]; do
    case $1 in
        --task-id)
            TASK_ID="$2"
            shift 2
            ;;
        --model)
            MODEL="$2"
            shift 2
            ;;
        --prompt-file)
            PROMPT_FILE="$2"
            shift 2
            ;;
        --instruction)
            INSTRUCTION="$2"
            shift 2
            ;;
        --worktree)
            WORKTREE="$2"
            shift 2
            ;;
        --inventory)
            INVENTORY_FILE="$2"
            shift 2
            ;;
        --denylist)
            DENYLIST_FILE="$2"
            shift 2
            ;;
        --max-age-days)
            MAX_AGE_DAYS="$2"
            shift 2
            ;;
        --heartbeat-seconds)
            HEARTBEAT_SECONDS="$2"
            shift 2
            ;;
        --timeout)
            TIMEOUT="$2"
            shift 2
            ;;
        --max-attempts)
            MAX_ATTEMPTS="$2"
            shift 2
            ;;
        --max-fallbacks)
            MAX_FALLBACKS="$2"
            shift 2
            ;;
        --log-dir)
            LOG_DIR="$2"
            shift 2
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --json)
            JSON_OUTPUT=true
            shift
            ;;
        --force-adhoc)
            FORCE_ADHOC=1
            shift
            ;;
        --reason)
            REASON_ARG="$2"
            shift 2
            ;;
        --reason=*)
            REASON_ARG="${1#--reason=}"
            shift
            ;;
        --allow-dirty)
            ALLOW_DIRTY=true
            shift
            ;;
        --skip-judge)
            SKIP_JUDGE=true
            shift
            ;;
        --auto-fallback)
            AUTO_FALLBACK=true
            shift
            ;;
        --skill)
            SKILL_NAME="$2"
            shift 2
            ;;
        --context-file)
            CONTEXT_FILES+=("$2")
            shift 2
            ;;
        --allowlist)
            ALLOWLIST_ARG="$2"
            shift 2
            ;;
        --help)
            echo "Uso: $0 --task-id <ID> --model <provider/model> --prompt-file <ruta> [--instruction <texto>] [--worktree <ruta>] [--inventory <ruta>] [--denylist <ruta>] [--max-age-days <N>] [--timeout <seg>] [--heartbeat-seconds <seg>] [--max-attempts <N>] [--max-fallbacks <N>] [--log-dir <ruta>] [--dry-run] [--json] [--allow-dirty] [--skip-judge] [--auto-fallback] [--skill <nombre>] [--allowlist <lista>] [--context-file <ruta>] [--force-adhoc --reason <motivo>]"
            exit 0
            ;;
        *)
            echo "Error: argumento desconocido $1" >&2
            exit 1
            ;;
    esac
done

# Validación de argumentos requeridos
if [[ -z "$TASK_ID" || -z "$MODEL" || ( -z "$PROMPT_FILE" && -z "$INSTRUCTION" ) ]]; then
    echo "Error: --task-id, --model y (--prompt-file o --instruction) son requeridos" >&2
    exit 1
fi

# --force-adhoc sin --worktree crea el worktree vía worktree-dispatch.sh,
# que exige --reason no vacío para registrar el bypass (T-289). Fallar
# aquí, antes de validar modelo, en vez de delegar un despacho condenado.
if [[ "${FORCE_ADHOC:-}" == "1" && -z "${WORKTREE:-}" && -z "${DRY_RUN:-}" ]]; then
    REASON_TRIMMED="$(printf '%s' "$REASON_ARG" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    if [[ -z "$REASON_TRIMMED" ]]; then
        echo "Error: --force-adhoc requiere --reason <motivo> no vacío (bypass registrado en bypass-ledger.jsonl)" >&2
        exit 1
    fi
fi

# T-296: el worker no recibe la skill del coordinador (32 KB); perfil coder.
if [[ "$SKILL_NAME" == "orchestrator" ]]; then
    echo "{\"status\":\"SKILL_COORDINATOR_FORBIDDEN\",\"skill\":\"orchestrator\",\"exit_code\":23}"
    exit 23
fi
# Resolución y validación de --skill
if [[ -n "$SKILL_NAME" ]]; then
    SKILL_FILE="$REPO_ROOT/.agents/skills/${SKILL_NAME}/SKILL.md"
    if [[ ! -f "$SKILL_FILE" ]]; then
        if [[ "$JSON_OUTPUT" == "true" ]]; then
            echo "{\"status\":\"SKILL_NOT_FOUND\",\"skill\":\"$SKILL_NAME\",\"exit_code\":23}"
        else
            echo "Error: Skill '$SKILL_NAME' no encontrada en $SKILL_FILE" >&2
        fi
        exit 23
    fi

fi

# Validación del modelo usando el script Python
validation_output=$(validate_model)
validation_exit=$?
if [[ $validation_exit -ne 0 ]]; then
    # El script Python ya emitió el JSON correspondiente
    echo "$validation_output"
    exit $validation_exit
fi

# T-298: caja validada contra el repo antes de despachar; hueco literal y parada.
for _tf in "$REPO_ROOT/.agents/tasks/task-${TASK_ID}.md" "$REPO_ROOT/.agents/tasks/task-${TASK_ID#T-}.md"; do
    if [[ -f "$_tf" && -f "$REPO_ROOT/scripts/agent/validate-sprint-planning.sh" ]]; then
        if ! bash "$REPO_ROOT/scripts/agent/validate-sprint-planning.sh" --box "$_tf" --root "$REPO_ROOT" >&2; then
            echo "{\"task_id\": \"$TASK_ID\", \"status\": \"BOX_INVALID\", \"exit_code\": 28}"
            exit 28
        fi
        break
    fi
done

# Si se proporciona --worktree, el dry-run también pasa la validación
# (T-281): dry-run simula el despacho real, no lo salta. Se ejecuta antes
# del atajo DRY_RUN_OK y, si es válido, el flujo sigue hasta ese atajo.
if [[ -n "$WORKTREE" && "${FORCE_ADHOC:-}" != "1" && "${AGENT_OS_TEST_MODE:-}" != "1" ]]; then
    WT_RESOLVED="$(cd "$WORKTREE" 2>/dev/null && pwd -P || echo "$WORKTREE")"
    DISPATCH_REGISTRY="${WORKTREE_REGISTRY:-$REPO_ROOT/.agents/context/dispatched.jsonl}"
    WT_TASK_ID="$TASK_ID" WT_RESOLVED="$WT_RESOLVED" WT_REGISTRY="$DISPATCH_REGISTRY" python3 - <<'PYEOF' || { echo "❌ --worktree no registrado para $TASK_ID (registro: $DISPATCH_REGISTRY)" >&2; exit 26; }
import json, os, sys
task_id, resolved, registry = os.environ["WT_TASK_ID"], os.environ["WT_RESOLVED"], os.environ["WT_REGISTRY"]
try: lines = open(registry, encoding="utf-8").read().splitlines()
except OSError: lines = []
for line in lines:
    try: e = json.loads(line)
    except Exception: continue
    if e.get("task_id") == task_id and e.get("worktree_path") == resolved: sys.exit(0)
print(json.dumps({"task_id": task_id, "status": "WORKTREE_NOT_REGISTERED",
  "error": f"--worktree {resolved} no registrado para {task_id} en {registry}; despacha primero con worktree-dispatch.sh o usa --force-adhoc", "exit_code": 26}))
sys.exit(26)
PYEOF
    # shellcheck source=lib/plan-gate.sh
    . "$REPO_ROOT/scripts/agent/lib/plan-gate.sh"
    WT_BASE="${PLAN_GATE_BASE:-origin/main}"
    WT_SPRINT_REL="$(plan_gate_find_sprint_rel "$REPO_ROOT" "$WT_BASE")"
    if [[ -n "$WT_SPRINT_REL" ]]; then
        PLAN_GATE_JSON=false
        plan_gate_check "$TASK_ID" "$WT_BASE" "$WT_SPRINT_REL" || exit 27
    fi
fi

# Modo dry-run
if [[ $DRY_RUN ]]; then
    echo "{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"DRY_RUN_OK\", \"exit_code\": 0}"
    exit 0
fi

# Crear directorio de logs
mkdir -p "$LOG_DIR"

# Si se proporciona --worktree, validarlo (T-281): un worktree dado a mano ya
# no salta las guardias de despacho. Debe estar en el registro de despachos
# (task_id + ruta resuelta) y pasar el gate plan-en-base leído de la base.
# --force-adhoc conserva el escape declarado previo (aviso, sin registro).
if [[ -n "$WORKTREE" ]]; then
    WT_RESOLVED="$(cd "$WORKTREE" 2>/dev/null && pwd -P || echo "$WORKTREE")"
    DISPATCH_REGISTRY="${WORKTREE_REGISTRY:-$REPO_ROOT/.agents/context/dispatched.jsonl}"
    if [[ "${FORCE_ADHOC:-}" != "1" && "${AGENT_OS_TEST_MODE:-}" != "1" ]]; then
        WT_TASK_ID="$TASK_ID" WT_RESOLVED="$WT_RESOLVED" WT_REGISTRY="$DISPATCH_REGISTRY" python3 - <<'PYEOF'
import json, os, sys
task_id, resolved, registry = os.environ["WT_TASK_ID"], os.environ["WT_RESOLVED"], os.environ["WT_REGISTRY"]
try:
    lines = open(registry, encoding="utf-8").read().splitlines()
except OSError:
    lines = []
for line in lines:
    try:
        e = json.loads(line)
    except Exception:
        continue
    if e.get("task_id") == task_id and e.get("worktree_path") == resolved:
        sys.exit(0)
print(json.dumps({"task_id": task_id, "status": "WORKTREE_NOT_REGISTERED",
  "error": f"--worktree {resolved} no registrado para {task_id} en {registry}; despacha primero con worktree-dispatch.sh o usa --force-adhoc",
  "exit_code": 26}))
sys.exit(26)
PYEOF
        WT_REG_RC=$?
        if [[ $WT_REG_RC -ne 0 ]]; then exit $WT_REG_RC; fi
        # Gate plan-en-base desde la base (fuente única lib/plan-gate.sh).
        # shellcheck source=lib/plan-gate.sh
        . "$REPO_ROOT/scripts/agent/lib/plan-gate.sh"
        WT_BASE="${PLAN_GATE_BASE:-origin/main}"
        WT_SPRINT_REL="$(plan_gate_find_sprint_rel "$REPO_ROOT" "$WT_BASE")"
        if [[ -n "$WT_SPRINT_REL" ]]; then
            PLAN_GATE_JSON=false
            if ! plan_gate_check "$TASK_ID" "$WT_BASE" "$WT_SPRINT_REL"; then
                exit 27
            fi
        fi
    else
        echo "[force-adhoc] --worktree dado sin validar contra registro ni gate (escape declarado T-281)" >&2
    fi
fi

# Si no se proporciona worktree, crear uno con reintentos y manejo robusto de errores
if [[ -z "$WORKTREE" ]]; then
    WORKTREE_DISPATCH_BIN="$(resolve_guarded_bin "${WORKTREE_DISPATCH_BIN:-}" "$REPO_ROOT/scripts/agent/worktree-dispatch.sh")"
    WT_MAX_ATTEMPTS=3
    WT_ATTEMPT=1
    while [[ $WT_ATTEMPT -le $WT_MAX_ATTEMPTS ]]; do
        set +e
        WT_FORCE_ARGS=()
        if [[ "${FORCE_ADHOC:-}" == "1" ]]; then WT_FORCE_ARGS=(--force-adhoc --reason "$REASON_ARG"); fi
        wt_out=$(bash "$WORKTREE_DISPATCH_BIN" --task-id "$TASK_ID" --profile coder ${WT_FORCE_ARGS[@]+"${WT_FORCE_ARGS[@]}"} --json 2>&1)
        wt_rc=$?
        set -e

        # Parsear salida JSON de forma segura
        wt_path=""
        wt_error=""
        if [[ $wt_rc -eq 0 ]]; then
            wt_path=$(python3 - <<'PYEOF'
import sys, json
try:
    data = json.loads(sys.stdin.read())
    path = data.get('worktree_path')
    if path:
        print(path)
except Exception:
    pass
PYEOF
<<< "$wt_out")
        fi

        if [[ -n "$wt_path" ]]; then
            WORKTREE="$wt_path"
            break
        fi

        # Extraer error del JSON si existe
        if [[ -z "$wt_error" ]]; then
            wt_error=$(python3 - <<'PYEOF'
import sys, json
try:
    data = json.loads(sys.stdin.read())
    err = data.get('error')
    if err:
        # Imprimir el error sin comillas extra para uso posterior
        print(err)
except Exception:
    pass
PYEOF
<<< "$wt_out")
        fi

        # Si no hay error en JSON, usar primeros 200 chars
        if [[ -z "$wt_error" ]]; then
            wt_error="${wt_out:0:200}"
        fi

        # Verificar si es error de lock y quedan intentos
        if [[ $WT_ATTEMPT -lt $WT_MAX_ATTEMPTS ]] && echo "$wt_out" | grep -qi '\.lock'; then
            echo "Advertencia: worktree-dispatch bloqueado por lock, reintentando en 2s (intento $WT_ATTEMPT/$WT_MAX_ATTEMPTS)" >&2
            sleep 2
            WT_ATTEMPT=$((WT_ATTEMPT + 1))
            continue
        fi

        # T-298: concurrencia no se disfraza ni se reintenta: parada y escalada.
        if echo "$wt_out" | grep -q 'CONCURRENCY_LIMIT_REACHED'; then
            if [[ "$JSON_OUTPUT" == "true" ]]; then
                echo "{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"CONCURRENCY_LIMIT_REACHED\", \"error\": \"Límite de concurrencia alcanzado: parada y escalada al operador; sin subagente nativo ni implementación del coordinador\", \"exit_code\": 29}"
            else
                echo "Error: límite de concurrencia alcanzado. Parada y escalada al operador; sin subagente nativo ni implementación del coordinador." >&2
            fi
            exit 29
        fi

        # Fallo definitivo
        if [[ "$JSON_OUTPUT" == "true" ]]; then
            # Escapar el error para JSON válido
            python3 - <<PYEOF
import json
import sys
task_id = "$TASK_ID"
model = "$MODEL"
error = """$wt_error"""
result = {"task_id": task_id, "model": model, "status": "WORKTREE_ERROR", "error": error, "exit_code": 24}
print(json.dumps(result))
PYEOF
        else
            echo "Error creando worktree: $wt_error" >&2
        fi
        exit 24
    done

    # Si se agotaron intentos sin éxito
    if [[ -z "$WORKTREE" ]]; then
        if [[ "$JSON_OUTPUT" == "true" ]]; then
            python3 - <<PYEOF
import json
task_id = "$TASK_ID"
model = "$MODEL"
error = "Agotados $WT_MAX_ATTEMPTS intentos creando worktree"
result = {"task_id": task_id, "model": model, "status": "WORKTREE_ERROR", "error": error, "exit_code": 24}
print(json.dumps(result))
PYEOF
        else
            echo "Error: Agotados $WT_MAX_ATTEMPTS intentos creando worktree" >&2
        fi
        exit 24
    fi
fi

# Leer el prompt (si PROMPT_FILE está definido y no vacío, leerlo; si no, iniciar vacío)
PROMPT=""
if [[ -n "$PROMPT_FILE" && -f "$PROMPT_FILE" ]]; then
    PROMPT=$(cat "$PROMPT_FILE")
fi

# Inject --context-file content as "## Contexto previo de ejecución" block at prompt start
if [[ ${#CONTEXT_FILES[@]} -gt 0 ]]; then
    CONTEXT_BLOCK=""
    for cf in "${CONTEXT_FILES[@]}"; do
        if [[ -f "$cf" ]]; then
            file_content=$(cat "$cf")
            if [[ -n "$CONTEXT_BLOCK" ]]; then
                CONTEXT_BLOCK="${CONTEXT_BLOCK}$'

---"
            fi
            CONTEXT_BLOCK="${CONTEXT_BLOCK}## Contexto previo de ejecución (${cf})"$'
'"${file_content}"
        fi
    done
    if [[ -n "$PROMPT" ]]; then
        PROMPT="${CONTEXT_BLOCK}"$'
'"${PROMPT}"
    else
        PROMPT="${CONTEXT_BLOCK}"
    fi
fi


# Si existe task file, añadir su contenido (soporta variantes con/sin prefijo T-)
TASK_FILES=("$REPO_ROOT/.agents/tasks/task-${TASK_ID}.md" "$REPO_ROOT/.agents/tasks/task-${TASK_ID#T-}.md")
TASK_FILE=""
for f in "${TASK_FILES[@]}"; do
    if [[ -f "$f" ]]; then
        TASK_FILE="$f"
        break
    fi
done
if [[ -n "$TASK_FILE" && -f "$TASK_FILE" && "$INSTRUCTION" != *"Caja de archivos"* ]]; then
    task_content=$(cat "$TASK_FILE")
    if [[ -n "$PROMPT" ]]; then
        PROMPT="$PROMPT"$'\n'"$task_content"
    else
        PROMPT="$task_content"
    fi
fi

# T-297: planificación única — si la instrucción ya trae la caja, el
# task file no se inyecta (arriba) y la instrucción va literal, sin recorte.
# Si se pasa --instruction, añadir literalmente su texto
if [[ -n "$INSTRUCTION" ]]; then
    if [[ -n "$PROMPT" ]]; then
        PROMPT="$PROMPT"$'\n'"$INSTRUCTION"
    else
        PROMPT="$INSTRUCTION"
    fi
fi

if [[ -z "$SKILL_NAME" && -f "$REPO_ROOT/.agents/profiles/coder.md" ]]; then
    # Perfil coder en extracto (titulares y reglas), no documento entero.
    CODER_EXTRACT=$(grep -E "^#|^- " "$REPO_ROOT/.agents/profiles/coder.md" | head -40)
    PROMPT="${PROMPT}"$'\n\n'"--- PERFIL CODER (extracto) ---"$'\n'"${CODER_EXTRACT}"
fi
if [[ -n "$SKILL_NAME" ]]; then
    SKILL_CONTENT=$(cat "$SKILL_FILE")
    PROMPT="${PROMPT}"$'\n\n'"--- SKILL: ${SKILL_NAME} ---"$'\n'"${SKILL_CONTENT}"$'\n'"--- FIN SKILL ---"$'\n'
fi

# Medir tiempo inicial en milisegundos (epoch)
T0=$(python3 -c "import time; print(int(time.time() * 1000))")

# Bucle de intentos con auto-fallback
CURRENT_MODEL="$MODEL"
CANDIDATE_IDX=0
logic_attempts=0
fallback_events=0
MODELS_TRIED=("$MODEL")

# Obtener candidatos de fallback al inicio si auto-fallback está activo
if [[ "$AUTO_FALLBACK" == "true" ]]; then
    mapfile -t CANDIDATES < <(list_fallback_candidates "$INVENTORY_FILE" "$DENYLIST_FILE" "$MAX_AGE_DAYS" "$MODEL")
fi

while true; do
    log_file="$LOG_DIR/attempt-$((CANDIDATE_IDX + 1)).log"
    judge_log_file="$LOG_DIR/judge-$((CANDIDATE_IDX + 1)).log"
    
    # Ejecutar opencode (stdout -> stderr/log para modo --json)
    set +e
    (cd "$WORKTREE" && timeout "$TIMEOUT" "${OPENCODE_BIN:-opencode}" run --archived --auto -m "$CURRENT_MODEL" "$PROMPT") > "$log_file" 2>&1 &
    worker_pid=$!
    if [ "${HEARTBEAT_SECONDS:-0}" -gt 0 ] 2>/dev/null; then
        hb_start=$(date +%s); hb_next=$((hb_start + HEARTBEAT_SECONDS))
        while kill -0 "$worker_pid" 2>/dev/null; do
            sleep 2
            kill -0 "$worker_pid" 2>/dev/null || break
            [ "$(date +%s)" -ge "$hb_next" ] || continue
            hb_next=$(( $(date +%s) + HEARTBEAT_SECONDS ))
            hb_files=$(git -C "$WORKTREE" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
            printf '{"heartbeat":true,"task_id":"%s","model":"%s","minutos":%s,"archivos_tocados":%s,"proceso_vivo":true}\n' \
                "$TASK_ID" "$CURRENT_MODEL" "$(( ($(date +%s) - hb_start) / 60 ))" "${hb_files:-0}" >&2
        done
    fi
    wait "$worker_pid"
    exit_code=$?
    set -e
    
    # Calcular duration_s (T0 y ahora, en segundos)
    now_ms=$(python3 -c "import time; print(int(time.time() * 1000))")
    duration_s=$(python3 -c "print(($now_ms - $T0) / 1000.0)")
    
    # Verificar si es error upstream para auto-fallback
    is_upstream=false
    if [[ "$AUTO_FALLBACK" == "true" ]] && is_upstream_error "$exit_code" "$log_file"; then
        is_upstream=true
    fi
    
    if [[ "$AUTO_FALLBACK" == "true" ]] && "$is_upstream"; then
        # NO increments logic_attempts ni ejecutes el juez
        # Rotar a siguiente candidato
        # Check if we've reached MAX_FALLBACKS limit
        if [[ $fallback_events -ge $MAX_FALLBACKS ]]; then
            if [[ $JSON_OUTPUT ]]; then
                models_tried_json="["
                for m in "${MODELS_TRIED[@]}"; do
                    models_tried_json+="\"$m\","
                done
                models_tried_json="${models_tried_json%,}"
                models_tried_json+="]"
                result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$CURRENT_MODEL\", \"status\": \"GATE_REQUIRED\", \"exit_code\": 30, \"reason\": \"MAX_FALLBACKS_REACHED\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $((logic_attempts + 1)), \"duration_s\": $duration_s, \"judge_exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
                echo "$result_json"
            else
                echo "Task $TASK_ID requires gate after $fallback_events fallbacks, model_used=$CURRENT_MODEL" >&2
                models_tried_json="["
                for m in "${MODELS_TRIED[@]}"; do
                    models_tried_json+="\"$m\","
                done
                models_tried_json="${models_tried_json%,}"
                models_tried_json+="]"
                result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$CURRENT_MODEL\", \"status\": \"GATE_REQUIRED\", \"exit_code\": 30, \"reason\": \"MAX_FALLBACKS_REACHED\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $((logic_attempts + 1)), \"duration_s\": $duration_s, \"judge_exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
            fi
            # Log to JSONL (fail-soft)
            mkdir -p "$WORKTREE/.agents/context" 2>/dev/null || true
            echo "$result_json" >> "$WORKTREE/.agents/context/opencode-dispatches.jsonl" 2>/dev/null || true
            exit 30
        fi

        if [[ $CANDIDATE_IDX -lt $(( ${#CANDIDATES[@]} - 1 )) ]]; then
            CANDIDATE_IDX=$((CANDIDATE_IDX + 1))
            CURRENT_MODEL="${CANDIDATES[$CANDIDATE_IDX]}"
            fallback_events=$((fallback_events + 1))
            MODELS_TRIED+=("$CURRENT_MODEL")
            # Imprimir aviso a stderr
            echo "Advertencia: auto-fallback rotando a $CURRENT_MODEL (intento $((CANDIDATE_IDX + 1)))" >&2
            continue  # reintentar con nuevo modelo
        else
            # Agotados todos los candidatos
            if [[ $JSON_OUTPUT ]]; then
                # Convertir array a JSON array de strings
                models_tried_json="["
                for m in "${MODELS_TRIED[@]}"; do
                    models_tried_json+="\"$m\","
                done
                models_tried_json="${models_tried_json%,}"
                models_tried_json+="]"
                result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"GATE_REQUIRED\", \"exit_code\": 30, \"reason\": \"ALL_CANDIDATES_EXHAUSTED\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $((logic_attempts + 1)), \"duration_s\": $duration_s, \"judge_exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
                echo "$result_json"
            else
                echo "Task $TASK_ID: all candidates exhausted after $fallback_events fallbacks, model_used=$CURRENT_MODEL" >&2
                models_tried_json="["
                for m in "${MODELS_TRIED[@]}"; do
                    models_tried_json+="\"$m\","
                done
                models_tried_json="${models_tried_json%,}"
                models_tried_json+="]"
                result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"GATE_REQUIRED\", \"exit_code\": 30, \"reason\": \"ALL_CANDIDATES_EXHAUSTED\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $((logic_attempts + 1)), \"duration_s\": $duration_s, \"judge_exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
            fi
            # Log to JSONL (fail-soft)
            mkdir -p "$WORKTREE/.agents/context" 2>/dev/null || true
            echo "$result_json" >> "$WORKTREE/.agents/context/opencode-dispatches.jsonl" 2>/dev/null || true
            exit 30
        fi
    fi
    
    # Ejecutar el juez (capturando el código real con set +e)
    set +e
    VERIFY_GOAL_ARGS=("--task-id" "$TASK_ID" "--fast" "--allow-dirty" "--strict" "--json")
    if [[ -n "$ALLOWLIST_ARG" ]]; then
        VERIFY_GOAL_ARGS+=("--allowlist" "$ALLOWLIST_ARG")
    fi
    VERIFY_GOAL_BIN_USED="$(resolve_guarded_bin "${VERIFY_GOAL_BIN:-}" "$REPO_ROOT/scripts/agent/verify-goal.sh")"
    echo "[guard] Juez: $VERIFY_GOAL_BIN_USED ${VERIFY_GOAL_ARGS[*]}" >&2
    (cd "$WORKTREE" && bash "$VERIFY_GOAL_BIN_USED" "${VERIFY_GOAL_ARGS[@]}") > "$judge_log_file" 2>&1
    judge_exit_code=$?
    set -e
    
    # Guardar salida literal del juez
    judge_output=$(cat "$judge_log_file")
    
    if [[ $judge_exit_code -eq 0 ]]; then
        if [[ $JSON_OUTPUT ]]; then
            # Build models_tried JSON array
            models_tried_json="["
            for m in "${MODELS_TRIED[@]}"; do
                models_tried_json+="\"$m\","
            done
            models_tried_json="${models_tried_json%,}"
            models_tried_json+="]"
            result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$CURRENT_MODEL\", \"status\": \"PASS\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $((logic_attempts + 1)), \"duration_s\": $duration_s, \"log_dir\": \"$LOG_DIR\", \"judge_exit_code\": $judge_exit_code, \"exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
            echo "$result_json"
        else
            echo "Task $TASK_ID passed with model $CURRENT_MODEL in attempt $((logic_attempts + 1))"
            # Build JSON for logging
            models_tried_json="["
            for m in "${MODELS_TRIED[@]}"; do
                models_tried_json+="\"$m\","
            done
            models_tried_json="${models_tried_json%,}"
            models_tried_json+="]"
            result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$CURRENT_MODEL\", \"status\": \"PASS\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $((logic_attempts + 1)), \"duration_s\": $duration_s, \"log_dir\": \"$LOG_DIR\", \"judge_exit_code\": $judge_exit_code, \"exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
        fi
        # Log to JSONL (fail-soft)
        mkdir -p "$WORKTREE/.agents/context" 2>/dev/null || true
        echo "$result_json" >> "$WORKTREE/.agents/context/opencode-dispatches.jsonl" 2>/dev/null || true
        exit 0
    fi
    
    logic_attempts=$((logic_attempts + 1))
    
    if [[ $logic_attempts -lt $MAX_ATTEMPTS ]]; then
        # Añadir la SALIDA LITERAL COMPLETA del juez al prompt
        PROMPT="$PROMPT"$'\n'"$(cat "$judge_log_file")"
        # Si es error upstream y auto-fallback, ya habría salido antes; aquí es fail normal
        continue
    fi
    
    # Si logic_attempts >= MAX_ATTEMPTS, emitir GATE_REQUIRED
    if [[ $JSON_OUTPUT ]]; then
        models_tried_json="["
        for m in "${MODELS_TRIED[@]}"; do
            models_tried_json+="\"$m\","
        done
        models_tried_json="${models_tried_json%,}"
        models_tried_json+="]"
        result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$CURRENT_MODEL\", \"status\": \"GATE_REQUIRED\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $logic_attempts, \"duration_s\": $duration_s, \"log_dir\": \"$LOG_DIR\", \"judge_exit_code\": $judge_exit_code, \"exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
        echo "$result_json"
    else
        echo "Task $TASK_ID requires gate after $logic_attempts attempts with model $CURRENT_MODEL"
        models_tried_json="["
        for m in "${MODELS_TRIED[@]}"; do
            models_tried_json+="\"$m\","
        done
        models_tried_json="${models_tried_json%,}"
        models_tried_json+="]"
        result_json="{\"task_id\": \"$TASK_ID\", \"model\": \"$CURRENT_MODEL\", \"status\": \"GATE_REQUIRED\", \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\", \"model_requested\": \"$MODEL\", \"attempts\": $logic_attempts, \"duration_s\": $duration_s, \"log_dir\": \"$LOG_DIR\", \"judge_exit_code\": $judge_exit_code, \"exit_code\": $exit_code, \"model_used\": \"$CURRENT_MODEL\", \"models_tried\": $models_tried_json, \"fallback_events\": $fallback_events}"
    fi
    # Log to JSONL (fail-soft)
    mkdir -p "$WORKTREE/.agents/context" 2>/dev/null || true
    echo "$result_json" >> "$WORKTREE/.agents/context/opencode-dispatches.jsonl" 2>/dev/null || true
    exit 30
done