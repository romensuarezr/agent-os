#!/usr/bin/env bash
# freellmapi-review.sh — resumen Markdown de solo lectura de FreeLLMAPI.
# Lista modelos del endpoint unificado, petición mínima a "auto" y diff
# opcional contra el YAML de proveedores. La clave se lee del entorno y
# nunca se imprime; los errores salen redactados.
set -euo pipefail

BASE_URL="${FREELLMAPI_BASE_URL:-http://<nodo-inferencia>:3001/v1}"
API_KEY="${FREELLMAPI_API_KEY:-}"
YAML_FILE=""
MODELS_FILE=""
OUTPUT=""

usage() {
  cat <<'EOF'
Uso: freellmapi-review.sh [--yaml <fichero>] [--models-file <fichero>] [-o <salida>]

Variables de entorno:
  FREELLMAPI_BASE_URL   Defecto: http://<nodo-inferencia>:3001/v1
  FREELLMAPI_API_KEY    Clave unificada (desde Infisical; nunca se imprime)

Opciones:
  --yaml <fichero>        YAML de proveedores para el diff de nombres
  --models-file <fichero> Respuesta guardada de GET /v1/models (sin red)
  -o <salida>             Escribir el resumen en un fichero
  --help                  Esta ayuda
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --yaml) YAML_FILE="$2"; shift 2 ;;
    --models-file) MODELS_FILE="$2"; shift 2 ;;
    -o) OUTPUT="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; usage >&2; exit 2 ;;
  esac
done

redact() {
  sed -E \
    -e 's/(Bearer)[[:space:]]+[A-Za-z0-9._-]+/\1 [REDACTED]/g' \
    -e 's/((api[_-]?key|token|secret|password)[=:])[[:space:]]*[^[:space:],}]+/\1[REDACTED]/gi' \
    -e 's/sk-[A-Za-z0-9_-]{8,}/[REDACTED]/g' \
    -e 's/ghp_[A-Za-z0-9]{8,}/[REDACTED]/g' \
    -e 's/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/[REDACTED]/g'
}

fetch_models() {
  if [ -n "$MODELS_FILE" ]; then
    cat "$MODELS_FILE"
  else
    curl -sS --max-time 30 -H "Authorization: Bearer ${API_KEY}" \
      "${BASE_URL%/}/models"
  fi
}

probe_auto() {
  if [ -n "$MODELS_FILE" ]; then
    echo "omitida (modo --models-file)"
    return
  fi
  local start end ms body
  start=$(date +%s%3N)
  body=$(curl -sS --max-time 60 -H "Authorization: Bearer ${API_KEY}" \
    -H 'Content-Type: application/json' \
    -d '{"model":"auto","messages":[{"role":"user","content":"Responde solo: OK"}],"max_tokens":8}' \
    "${BASE_URL%/}/chat/completions" 2>&1) || true
  end=$(date +%s%3N); ms=$((end - start))
  if printf '%s' "$body" | grep -qi 'OK'; then
    echo "OK (${ms} ms)"
  else
    echo "FALLO (${ms} ms): $(printf '%s' "$body" | head -c 300 | redact)"
  fi
}

MODELS_JSON=$(fetch_models 2>&1) || true
MODEL_IDS=$(printf '%s' "$MODELS_JSON" | grep -oE '"id"[[:space:]]*:[[:space:]]*"[^"]+"' \
  | sed -E 's/.*"([^"]+)"$/\1/' | sort -u || true)
MODEL_COUNT=$(printf '%s\n' "$MODEL_IDS" | grep -c . || true)

{
  echo "# FreeLLMAPI — revisión $(date +%F)"
  echo
  echo "- Endpoint: ${BASE_URL}"
  echo "- Modelos servidos: ${MODEL_COUNT}"
  echo "- Petición mínima a auto: $(probe_auto)"
  echo
  echo "## Modelos (primeros 40)"
  echo
  printf '%s\n' "$MODEL_IDS" | head -40 | sed 's/^/- /'
  if [ -n "$YAML_FILE" ] && [ -f "$YAML_FILE" ]; then
    echo
    echo "## Proveedores del YAML sin modelo servido aparente"
    echo
    # Comparación laxa por nombre en minúsculas contra los ids de modelo.
    grep -E '^[[:space:]]*- nombre:' "$YAML_FILE" \
      | sed -E 's/.*nombre:[[:space:]]*//' \
      | while IFS= read -r name; do
          key=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')
          if ! printf '%s' "$MODEL_IDS" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9\n' | grep -q "$key"; then
            echo "- ${name} (revisar: puede servir con otro nombre de modelo)"
          fi
        done
  fi
} | redact > /tmp/freellmapi-review.$$.md

if [ -n "$OUTPUT" ]; then
  mv /tmp/freellmapi-review.$$.md "$OUTPUT"
  echo "Resumen en ${OUTPUT}"
else
  cat /tmp/freellmapi-review.$$.md
  rm -f /tmp/freellmapi-review.$$.md
fi
