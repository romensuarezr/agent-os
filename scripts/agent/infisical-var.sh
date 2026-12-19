#!/usr/bin/env bash
# infisical-var.sh — Una variable, un comando: crear/actualizar en Infisical,
# propagar al .env del nodo consumidor y verificar presencia sin imprimir
# el valor nunca (ni fragmento ni longitud).
# Uso: bash scripts/agent/infisical-var.sh set <CLAVE> --env-file <ruta>
#        [--node <nodo>] [--path /<carpeta>] [--env <e>] (--stdin | --generate[=N])
# El valor solo entra por stdin o se genera; en argv se rechaza (exit 2).
# Salud del endpoint antes de tocar credenciales: /api/status debe dar 200.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SECRETS_BIN="${AGENT_OS_SECRETS_BIN:-$SCRIPT_DIR/secrets.sh}"
MATERIALIZE_BIN="${AGENT_OS_MATERIALIZE_BIN:-$SCRIPT_DIR/materialize-secrets.sh}"
fail() { python3 -c 'import json,sys; print(json.dumps({"status":"error","detail":sys.argv[1]},ensure_ascii=False))' "$1"; exit "${2:-1}"; }
[ "${1:-}" = "set" ] || fail "uso: infisical-var.sh set <CLAVE> --env-file <ruta> (--stdin|--generate[=N])" 2
KEY="${2:-}"; shift 2 || true
[ -n "$KEY" ] || fail "falta <CLAVE>" 2
ENV_FILE=""; NODE=""; FOLDER=""; ENV_NAME=""; MODE=""
while [ $# -gt 0 ]; do case "$1" in
  --env-file) ENV_FILE="${2:-}"; shift 2;;
  --node) NODE="${2:-}"; shift 2;;
  --path) FOLDER="${2:-}"; shift 2;;
  --env) ENV_NAME="${2:-}"; shift 2;;
  --stdin) MODE="--stdin"; shift;;
  --generate|--generate=*) MODE="$1"; shift;;
  *) fail "argumento no admitido: $1 (el valor nunca va en argv)" 2;;
esac; done
[ -n "$ENV_FILE" ] || fail "falta --env-file <ruta del .env consumidor>" 2
[ -n "$MODE" ] || fail "falta --stdin o --generate" 2
# 1) Salud del endpoint antes de tocar credenciales.
if [ -n "${INFISICAL_API_URL:-}" ] && [ "${AGENT_OS_SKIP_HEALTH:-}" != "1" ]; then
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "${INFISICAL_API_URL%/}/status" 2>/dev/null || echo 000)"
  [ "$code" = "200" ] || fail "endpoint Infisical no saludable (/api/status=$code): resolver endpoint vigente desde fleet.yaml/Coolify antes de tocar credenciales"
fi
# 2) Crear/actualizar en la bóveda (valor por stdin, sin eco).
args=(set "$KEY" "$MODE" --json)
[ -n "$FOLDER" ] && args+=(--path "$FOLDER")
[ -n "$ENV_NAME" ] && args+=(--env "$ENV_NAME")
bash "$SECRETS_BIN" "${args[@]}" >/dev/null || fail "secrets.sh set falló para $KEY; parada sin propagar"
# 3) Propagar al .env del consumidor (catálogo del repo destino manda).
target_dir="$(cd "$(dirname "$ENV_FILE")" 2>/dev/null && pwd)" || fail "directorio de --env-file no existe"
bash "$MATERIALIZE_BIN" --path "$target_dir" --apply --force --json >/dev/null \
  || fail "materialize-secrets falló propagando $KEY; parada"
# 4) Verificar presencia por nombre y hash truncado, sin valor.
python3 - "$KEY" "$ENV_FILE" "$NODE" <<'PY'
import hashlib, json, os, sys
key, env_file, node = sys.argv[1], sys.argv[2], sys.argv[3]
value = None
if os.path.isfile(env_file):
    for line in open(env_file, errors="ignore"):
        if line.startswith(key + "="):
            value = line.split("=", 1)[1].strip().strip('"').strip("'")
if not value:
    print(json.dumps({"status": "error", "detail": f"{key} no presente en el .env consumidor tras propagar"}, ensure_ascii=False))
    sys.exit(1)
print(json.dumps({"status": "ok", "clave": key, "nodo": node or None,
                  "presente_en_destino": True,
                  "sha256_truncado": hashlib.sha256(value.encode()).hexdigest()[:12]},
                 ensure_ascii=False))
PY
