#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Configuración de rutas y valores por defecto
INVENTORY_FILE=${INVENTORY_FILE:-$REPO_ROOT/.agents/config/model-inventory.yaml}
DENYLIST_FILE=${DENYLIST_FILE:-$REPO_ROOT/.agents/config/model-denylist.yaml}
MAX_AGE_DAYS=${MAX_AGE_DAYS:-7}
TIMEOUT=${TIMEOUT:-300}
MAX_ATTEMPTS=${MAX_ATTEMPTS:-3}
LOG_DIR=${LOG_DIR:-/tmp/opencode-dispatch}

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
        --timeout)
            TIMEOUT="$2"
            shift 2
            ;;
        --max-attempts)
            MAX_ATTEMPTS="$2"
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
        --allow-dirty)
            ALLOW_DIRTY=true
            shift
            ;;
        --skip-judge)
            SKIP_JUDGE=true
            shift
            ;;
        --help)
            echo "Uso: $0 --task-id <ID> --model <provider/model> --prompt-file <ruta> [--instruction <texto>] [--worktree <ruta>] [--inventory <ruta>] [--denylist <ruta>] [--max-age-days <N>] [--timeout <seg>] [--max-attempts <N>] [--log-dir <ruta>] [--dry-run] [--json] [--allow-dirty] [--skip-judge]"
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

# Validación del modelo usando el script Python
validation_output=$(validate_model)
validation_exit=$?
if [[ $validation_exit -ne 0 ]]; then
    # El script Python ya emitió el JSON correspondiente
    echo "$validation_output"
    exit $validation_exit
fi

# Modo dry-run
if [[ $DRY_RUN ]]; then
    echo "{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"DRY_RUN_OK\", \"exit_code\": 0}"
    exit 0
fi

# Crear directorio de logs
mkdir -p "$LOG_DIR"

# Si no se proporciona worktree, crear uno
if [[ -z "$WORKTREE" ]]; then
    WORKTREE=$(bash "$REPO_ROOT/scripts/agent/worktree-dispatch.sh" --task-id "$TASK_ID" --profile coder --json | python3 -c "import sys, json; print(json.load(sys.stdin)['worktree_path'])")
fi

# Leer el prompt (si PROMPT_FILE está definido y no vacío, leerlo; si no, iniciar vacío)
PROMPT=""
if [[ -n "$PROMPT_FILE" && -f "$PROMPT_FILE" ]]; then
    PROMPT=$(cat "$PROMPT_FILE")
fi

# Si existe task file, añadir su contenido
TASK_FILE="$REPO_ROOT/.agents/tasks/task-${TASK_ID}.md"
if [[ -f "$TASK_FILE" ]]; then
    task_content=$(cat "$TASK_FILE")
    if [[ -n "$PROMPT" ]]; then
        PROMPT="$PROMPT"$'\n'"$task_content"
    else
        PROMPT="$task_content"
    fi
fi

# Si se pasa --instruction, añadir literalmente su texto
if [[ -n "$INSTRUCTION" ]]; then
    if [[ -n "$PROMPT" ]]; then
        PROMPT="$PROMPT"$'\n'"$INSTRUCTION"
    else
        PROMPT="$INSTRUCTION"
    fi
fi

# Medir tiempo inicial en milisegundos (epoch)
T0=$(python3 -c "import time; print(int(time.time() * 1000))")

# Bucle de intentos
for ((attempt=1; attempt<=MAX_ATTEMPTS; attempt++)); do
    log_file="$LOG_DIR/attempt-$attempt.log"
    judge_log_file="$LOG_DIR/judge-$attempt.log"
    
    # Ejecutar opencode (stdout -> stderr/log para modo --json)
    set +e
    (cd "$WORKTREE" && timeout "$TIMEOUT" "${OPENCODE_BIN:-opencode}" run --archived --auto -m "$MODEL" "$PROMPT") > "$log_file" 2>&1
    exit_code=$?
    set -e
    
    # Calcular duration_s (T0 y ahora, en segundos)
    now_ms=$(python3 -c "import time; print(int(time.time() * 1000))")
    duration_s=$(python3 -c "print(($now_ms - $T0) / 1000.0)")
    
    if [[ $SKIP_JUDGE ]]; then
        # Sin juez, éxito inmediato
        if [[ $JSON_OUTPUT ]]; then
            echo "{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"PASS\", \"attempts\": $attempt, \"duration_s\": $duration_s, \"log_dir\": \"$LOG_DIR\", \"judge_exit_code\": 0, \"exit_code\": $exit_code}"
        else
            echo "Task $TASK_ID passed with model $MODEL in attempt $attempt"
        fi
        exit 0
    fi
    
    # Ejecutar el juez (capturando el código real con set +e)
    set +e
    (cd "$WORKTREE" && bash "${VERIFY_GOAL_BIN:-$REPO_ROOT/scripts/agent/verify-goal.sh}" --task-id "$TASK_ID" --fast --allow-dirty --json) > "$judge_log_file" 2>&1
    judge_exit_code=$?
    set -e
    
    # Guardar salida literal del juez
    judge_output=$(cat "$judge_log_file")
    
    if [[ $judge_exit_code -eq 0 ]]; then
        if [[ $JSON_OUTPUT ]]; then
            echo "{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"PASS\", \"attempts\": $attempt, \"duration_s\": $duration_s, \"log_dir\": \"$LOG_DIR\", \"judge_exit_code\": $judge_exit_code, \"exit_code\": $exit_code}"
        else
            echo "Task $TASK_ID passed with model $MODEL in attempt $attempt"
        fi
        exit 0
    fi
    
    if [[ $attempt -lt $MAX_ATTEMPTS ]]; then
        # Añadir la SALIDA LITERAL COMPLETA del juez al prompt
        PROMPT="$PROMPT"$'\n'"$(cat "$judge_log_file")"
    fi
done

# Si se agotaron los intentos, emitir GATE_REQUIRED
now_ms=$(python3 -c "import time; print(int(time.time() * 1000))")
duration_s=$(python3 -c "print(($now_ms - $T0) / 1000.0)")

if [[ $JSON_OUTPUT ]]; then
    echo "{\"task_id\": \"$TASK_ID\", \"model\": \"$MODEL\", \"status\": \"GATE_REQUIRED\", \"attempts\": $MAX_ATTEMPTS, \"duration_s\": $duration_s, \"log_dir\": \"$LOG_DIR\", \"judge_exit_code\": $judge_exit_code, \"exit_code\": $exit_code}"
else
    echo "Task $TASK_ID requires gate after $MAX_ATTEMPTS attempts with model $MODEL"
fi
exit 30