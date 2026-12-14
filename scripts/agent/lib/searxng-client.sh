#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/lib/searxng-client.sh — Cliente determinista CLI para SearXNG
# ==============================================================================
# Cliente ligero en Bash POSIX para interactuar con el motor de meta-búsqueda
# soberana SearXNG ($0 tokens, privacidad garantizada).
#
# Principios:
#   - Salida primaria por stdout en formato Markdown estructurado.
#   - Semántica estricta de disponibilidad: exit 0 si está activo y accesible;
#     degrada limpiamente con código 2 si está inactivo/no configurado.
#   - Fail-soft: nunca bloquea la ejecución del proceso padre ante errores de red.
#   - Cero dependencias externas (curl + python3 estándar).
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/agent/lib/cli-help.sh
source "$SCRIPT_DIR/cli-help.sh" 2>/dev/null || {
  show_help() { echo "$@"; exit 0; }
}

for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "searxng-client.sh" \
      "bash scripts/agent/lib/searxng-client.sh [--query <TEXT>] [--timeout <SEC>] [--output <FILE>] [--append] [--check] [--json]" \
      "Cliente determinista CLI para interactuar con el motor de meta-búsqueda soberano SearXNG ($0)." \
      "--query <string>      Texto de la consulta técnica a buscar (emite Markdown por stdout)" \
      "--timeout <seg>       Timeout máximo en segundos (defecto: 10s para query, 3s para check)" \
      "--output <path>       Ruta opcional donde guardar el resultado en Markdown" \
      "--append              Añade el resultado al final de --output en lugar de sobrescribir" \
      "--check               Sonda de salud: exit 0 si activo/alcanzable, exit 2 si inactivo/no-configurado" \
      "--json                Emite salida estructurada JSON con metadatos" \
      "-h, --help            Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/lib/searxng-client.sh --check" \
      "ejemplo: bash scripts/agent/lib/searxng-client.sh --query 'Arquitectura micro frontends Next.js 15'" \
      "ejemplo: bash scripts/agent/lib/searxng-client.sh --query 'Deep research' --output /tmp/res.md"
  fi
done

QUERY=""
TIMEOUT=""
OUTPUT_FILE=""
APPEND_MODE=false
CHECK_MODE=false
JSON_MODE=false

while [ $# -gt 0 ]; do
  case "$1" in
    --query)
      QUERY="${2:-}"
      shift 2
      ;;
    --timeout)
      TIMEOUT="${2:-}"
      shift 2
      ;;
    --output)
      OUTPUT_FILE="${2:-}"
      shift 2
      ;;
    --append)
      APPEND_MODE=true
      shift
      ;;
    --check)
      CHECK_MODE=true
      shift
      ;;
    --json)
      JSON_MODE=true
      shift
      ;;
    -h|--help)
      exit 0
      ;;
    *)
      echo "❌ Error: argumento desconocido '$1'." >&2
      exit 1
      ;;
  esac
done

# Resolver URL de SearXNG (entorno o fleet.yaml con resolución multinivel)
resolve_searxng_url() {
  if [ -n "${SEARXNG_API_URL:-}" ]; then
    echo "$SEARXNG_API_URL"
    return 0
  fi
  local root
  root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

  local u
  u=$(python3 -c "
import os, sys, yaml

fleet_env = os.environ.get('FLEET_FILE')
if fleet_env:
    candidates = [fleet_env]
else:
    root = sys.argv[1]
    candidates = [
        os.path.join(root, '.agents/config/fleet.yaml'),
        os.path.join(root, 'config/fleet.yaml'),
        os.path.expanduser('~/.agents/config/fleet.yaml'),
    ]
    try:
        import pwd
        real_home = pwd.getpwuid(os.getuid()).pw_dir
        real_fleet = os.path.join(real_home, '.agents/config/fleet.yaml')
        if real_fleet not in candidates:
            candidates.append(real_fleet)
    except Exception:
        pass

for cand in candidates:
    if not os.path.isfile(cand):
        continue
    try:
        with open(cand, 'r', encoding='utf-8') as f:
            d = yaml.safe_load(f) or {}
        nodes = d.get('nodes', {})
        for nname, ndata in nodes.items():
            svcs = ndata.get('services', {})
            if 'searxng' in svcs:
                s = svcs['searxng']
                url = ''
                if isinstance(s, dict):
                    url = s.get('endpoint') or s.get('url') or ''
                elif isinstance(s, str):
                    url = s
                if url and 'example.com' not in url:
                    print(url)
                    sys.exit(0)
    except Exception:
        continue
sys.exit(1)
" "$root" 2>/dev/null || true)

  if [ -n "$u" ] && [ "$u" != "None" ]; then
    echo "$u"
    return 0
  fi
  return 1
}

# Resolver URL de FreeLLMAPI (entorno o fleet.yaml - puerto 3001 / nodo de inferencia)
resolve_freellmapi_url() {
  if [ -n "${FREELLMAPI_URL:-}" ]; then
    echo "$FREELLMAPI_URL"
    return 0
  fi
  local root
  root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

  local u
  u=$(python3 -c "
import os, sys, yaml

fleet_env = os.environ.get('FLEET_FILE')
if fleet_env:
    candidates = [fleet_env]
else:
    root = sys.argv[1]
    candidates = [
        os.path.join(root, '.agents/config/fleet.yaml'),
        os.path.join(root, 'config/fleet.yaml'),
        os.path.expanduser('~/.agents/config/fleet.yaml'),
    ]
    try:
        import pwd
        real_home = pwd.getpwuid(os.getuid()).pw_dir
        real_fleet = os.path.join(real_home, '.agents/config/fleet.yaml')
        if real_fleet not in candidates:
            candidates.append(real_fleet)
    except Exception:
        pass

for cand in candidates:
    if not os.path.isfile(cand):
        continue
    try:
        with open(cand, 'r', encoding='utf-8') as f:
            d = yaml.safe_load(f) or {}
        nodes = d.get('nodes', {}) or {}
        for nname, ndata in nodes.items():
            if not isinstance(ndata, dict):
                continue
            svcs = ndata.get('services', {}) or {}
            if not isinstance(svcs, dict) or 'freellmapi' not in svcs:
                continue
            host = ndata.get('host') or ndata.get('ip') or ndata.get('address') or ''
            s = svcs['freellmapi']
            url = ''
            if isinstance(s, dict):
                url = s.get('endpoint') or s.get('url') or ''
                if not url and s.get('port') and host:
                    url = 'http://{}:{}'.format(host, s['port'])
            elif isinstance(s, bool):
                url = ''
            elif isinstance(s, int):
                if host:
                    url = 'http://{}:{}'.format(host, s)
            elif isinstance(s, str):
                v = s.strip()
                if v.isdigit() and host:
                    url = 'http://{}:{}'.format(host, v)
                elif '://' in v:
                    url = v
                elif v:
                    url = 'http://' + v
            url = str(url).strip()
            # Descartar placeholders de ejemplo, nunca IPs hardcodeadas.
            if url and 'example.com' not in url and '<' not in url and '>' not in url:
                print(url)
                sys.exit(0)
    except Exception:
        continue
sys.exit(1)
" "$root" 2>/dev/null || true)

  if [ -n "$u" ] && [ "$u" != "None" ]; then
    echo "$u"
    return 0
  fi
  return 1
}

# Normaliza la base de FreeLLMAPI: acepta URL con o sin /v1 (fleet.yaml/env).
# Imprime siempre la base SIN /v1 para poder añadir /v1/search sin duplicar.
freellmapi_base_url() {
  local raw="${1:-}"
  if [ -z "$raw" ]; then
    return 1
  fi
  raw="${raw%/}"
  if [ "${raw##*/}" = "v1" ]; then
    raw="${raw%/v1}"
  fi
  printf "%s" "$raw"
}

freellmapi_is_configured() {
  local _url
  _url="$(resolve_freellmapi_url 2>/dev/null || true)"
  [ -n "$_url" ] && [ -n "${FREELLMAPI_API_KEY:-}" ]
}

# Fallback a FreeLLMAPI /v1/search — devuelve exit 0 si tuvo exito
freellmapi_search_fallback() {
  local query="$1"
  local timeout="${2:-10}"
  local freellmapi_url
  freellmapi_url="$(resolve_freellmapi_url 2>/dev/null || true)"

  if [ -z "$freellmapi_url" ] || [ -z "${FREELLMAPI_API_KEY:-}" ]; then
    return 2
  fi

  local response
  local rc=0
  response=$(FREELLMAPI_API_KEY="$FREELLMAPI_API_KEY" python3 -c "
import urllib.request, json, sys, os

query = sys.argv[1]
base_url = sys.argv[2].rstrip('/')
api_key = os.environ.get('FREELLMAPI_API_KEY', '')
timeout = float(sys.argv[3])

url = f'{base_url}/v1/search'
payload = json.dumps({'query': query, 'limit': 5}).encode('utf-8')

req = urllib.request.Request(
    url,
    data=payload,
    headers={
        'Content-Type': 'application/json',
        'Authorization': f'Bearer {api_key}',
        'User-Agent': 'agent-os-searxng-client/1.0-freellmapi-fallback'
    },
    method='POST'
)
try:
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        print(resp.read().decode('utf-8'))
except Exception as e:
    sys.stderr.write(str(e) + chr(10))
    sys.exit(2)
" "$query" "$freellmapi_url" "$timeout" 2>/dev/null) || rc=$?

  if [ "$rc" -ne 0 ] || [ -z "$response" ]; then
    return 2
  fi

  # Formatear resultados como Markdown estilo SearXNG
  python3 -c "
import json, sys
raw = sys.argv[1]
query = sys.argv[2]
json_mode = (sys.argv[3] == 'true')
try:
    data = json.loads(raw)
except Exception:
    sys.exit(1)
results = data.get('results', [])
if json_mode:
    print(json.dumps({
        'ok': True,
        'query': query,
        'source': 'freellmapi',
        'count': len(results),
        'results': results[:10]
    }))
else:
    md = [f'## Resultados de Búsqueda Soberana: {query} (FreeLLMAPI /v1/search fallback)']
    if not results:
        md.append('_No se encontraron resultados relevantes._')
    else:
        for i, r in enumerate(results[:10], 1):
            title = r.get('title', 'Sin título').strip()
            url = r.get('url', '').strip()
            content = r.get('content', '').strip()
            md.append(f'{i}. **[{title}]({url})** \`[FreeLLMAPI]\`')
            if content:
                md.append(f'   {content}')
            else:
                md.append('')
    print(chr(10).join(md))
" "$response" "$query" "${JSON_MODE:-false}" || return 2

  return 0
}

# ------------------------------------------------------------------------------
# MODO: --check (Sonda de salud fail-soft)
# ------------------------------------------------------------------------------
if [ "$CHECK_MODE" = true ]; then
  CHECK_TIMEOUT="${TIMEOUT:-3}"
  SEARCH_URL="$(resolve_searxng_url || true)"

  if [ -z "$SEARCH_URL" ]; then
    if [ "$JSON_MODE" = true ]; then
      python3 -c '
import json
print(json.dumps({"status": "inactive", "active": False, "reason": "not_configured"}))
'
    else
      echo "[INACTIVO] SearXNG no está configurado (defina SEARXNG_API_URL o declare en fleet.yaml)." >&2
    fi
    # Informar sobre FreeLLMAPI fallback sin romper exit code
    if freellmapi_is_configured; then
      FREELLMAPI_URL="$(resolve_freellmapi_url 2>/dev/null || true)"
      if [ "$JSON_MODE" = true ]; then
        python3 -c "import json; print(json.dumps({'freellmapi_fallback': True, 'url': '$FREELLMAPI_URL'}))"
      else
        echo "[INFO] FreeLLMAPI /v1/search disponible como fallback en $FREELLMAPI_URL" >&2
      fi
    fi
    exit 2
  fi

  # Probar conectividad HTTP rápida (healthz o raíz)
  HTTP_CODE=0
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -m "$CHECK_TIMEOUT" "$SEARCH_URL/healthz" 2>/dev/null || true)
  if [ "$HTTP_CODE" -eq 0 ] || [ "$HTTP_CODE" -ge 400 ]; then
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -m "$CHECK_TIMEOUT" "$SEARCH_URL/" 2>/dev/null || true)
  fi

  if [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 400 ]; then
    if [ "$JSON_MODE" = true ]; then
      python3 -c "
import json
print(json.dumps({'status': 'active', 'active': True, 'url': '$SEARCH_URL', 'http_code': $HTTP_CODE}))
"
    else
      echo "[ACTIVO] SearXNG responde en $SEARCH_URL (HTTP $HTTP_CODE)."
    fi
    # Informar también de FreeLLMAPI si está configurado
    if freellmapi_is_configured; then
      FREELLMAPI_URL="$(resolve_freellmapi_url 2>/dev/null || true)"
      if [ "$JSON_MODE" = true ]; then
        python3 -c "import json; print(json.dumps({'freellmapi_fallback': True, 'url': '$FREELLMAPI_URL'}))"
      else
        echo "[INFO] FreeLLMAPI /v1/search disponible como fallback en $FREELLMAPI_URL" >&2
      fi
    fi
    exit 0
  else
    if [ "$JSON_MODE" = true ]; then
      python3 -c "
import json
print(json.dumps({'status': 'inactive', 'active': False, 'reason': 'unreachable', 'url': '$SEARCH_URL', 'http_code': $HTTP_CODE}))
"
    else
      echo "[INACTIVO] SearXNG inalcanzable en $SEARCH_URL (HTTP $HTTP_CODE o timeout)." >&2
    fi
    # Informar sobre FreeLLMAPI fallback si está configurado
    if freellmapi_is_configured; then
      FREELLMAPI_URL="$(resolve_freellmapi_url 2>/dev/null || true)"
      if [ "$JSON_MODE" = true ]; then
        python3 -c "import json; print(json.dumps({'freellmapi_fallback': True, 'url': '$FREELLMAPI_URL'}))"
      else
        echo "[INFO] FreeLLMAPI /v1/search disponible como fallback en $FREELLMAPI_URL" >&2
      fi
    fi
    exit 2
  fi
fi

# ------------------------------------------------------------------------------
# MODO: --query (Consulta de Búsqueda Soberana)
# ------------------------------------------------------------------------------
if [ -z "$QUERY" ]; then
  echo "❌ Error: Debe especificar una consulta con --query o usar --check." >&2
  exit 1
fi

QUERY_TIMEOUT="${TIMEOUT:-10}"
SEARCH_URL="$(resolve_searxng_url || true)"

if [ -z "$SEARCH_URL" ]; then
  FREELLMAPI_FALLBACK_OUTPUT=""
  FREELLMAPI_FALLBACK_RC=0
  FREELLMAPI_FALLBACK_OUTPUT=$(freellmapi_search_fallback "$QUERY" "$QUERY_TIMEOUT") || FREELLMAPI_FALLBACK_RC=$?
  if [ "$FREELLMAPI_FALLBACK_RC" -eq 0 ] && [ -n "$FREELLMAPI_FALLBACK_OUTPUT" ]; then
    printf "%s\n" "$FREELLMAPI_FALLBACK_OUTPUT"
    if [ -n "$OUTPUT_FILE" ]; then
      mkdir -p "$(dirname "$OUTPUT_FILE")"
      if [ "$APPEND_MODE" = true ]; then
        printf "\n%s\n" "$FREELLMAPI_FALLBACK_OUTPUT" >> "$OUTPUT_FILE"
      else
        printf "%s\n" "$FREELLMAPI_FALLBACK_OUTPUT" > "$OUTPUT_FILE"
      fi
    fi
    exit 0
  fi
  if [ "$JSON_MODE" = true ]; then
    python3 -c '
import json
print(json.dumps({"ok": False, "error": "SearXNG no configurado"}))
'
  else
    echo "❌ Error: SearXNG no está configurado en fleet.yaml ni en SEARXNG_API_URL." >&2
  fi
  exit 2
fi

RAW_RESPONSE=""
RC_CURL=0
RAW_RESPONSE=$(python3 -c "
import urllib.parse, urllib.request, json, sys

query = sys.argv[1]
base_url = sys.argv[2].rstrip('/')
timeout = float(sys.argv[3])

params = urllib.parse.urlencode({'q': query, 'format': 'json'})
url = f'{base_url}/search?{params}'

req = urllib.request.Request(url, headers={'User-Agent': 'agent-os-searxng-client/1.0'})
try:
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        print(resp.read().decode('utf-8'))
except Exception as e:
    sys.stderr.write(f'HTTP request error: {e}\n')
    sys.exit(2)
" "$QUERY" "$SEARCH_URL" "$QUERY_TIMEOUT") || RC_CURL=$?

if [ "$RC_CURL" -ne 0 ] || [ -z "$RAW_RESPONSE" ]; then
  FREELLMAPI_FALLBACK_OUTPUT=""
  FREELLMAPI_FALLBACK_RC=0
  FREELLMAPI_FALLBACK_OUTPUT=$(freellmapi_search_fallback "$QUERY" "$QUERY_TIMEOUT") || FREELLMAPI_FALLBACK_RC=$?
  if [ "$FREELLMAPI_FALLBACK_RC" -eq 0 ] && [ -n "$FREELLMAPI_FALLBACK_OUTPUT" ]; then
    printf "%s\n" "$FREELLMAPI_FALLBACK_OUTPUT"
    if [ -n "$OUTPUT_FILE" ]; then
      mkdir -p "$(dirname "$OUTPUT_FILE")"
      if [ "$APPEND_MODE" = true ]; then
        printf "\n%s\n" "$FREELLMAPI_FALLBACK_OUTPUT" >> "$OUTPUT_FILE"
      else
        printf "%s\n" "$FREELLMAPI_FALLBACK_OUTPUT" > "$OUTPUT_FILE"
      fi
    fi
    exit 0
  fi
  if [ "$JSON_MODE" = true ]; then
    python3 -c "
import json
print(json.dumps({'ok': False, 'error': 'Fallo de comunicacion con SearXNG', 'exit_code': $RC_CURL}))
"
  else
    echo "❌ Error: No se pudo obtener respuesta de SearXNG en $SEARCH_URL." >&2
  fi
  exit 2
fi

# Formatear Markdown o JSON según modo
OUTPUT_TEXT=$(python3 - "$RAW_RESPONSE" "$QUERY" "$JSON_MODE" <<'PYEOF'
import json, sys

raw = sys.argv[1]
query = sys.argv[2]
json_mode = (sys.argv[3] == 'true')

try:
    data = json.loads(raw)
except Exception:
    if json_mode:
        print(json.dumps({'ok': False, 'error': 'Invalid JSON from engine'}))
    else:
        print(raw)
    sys.exit(0)

results = data.get('results', [])
if json_mode:
    print(json.dumps({
        'ok': True,
        'query': query,
        'count': len(results),
        'results': results[:10]
    }))
else:
    md = [f'## Resultados de Búsqueda Soberana: {query}\n']
    if not results:
        md.append('_No se encontraron resultados relevantes._')
    else:
        for i, r in enumerate(results[:10], 1):
            title = r.get('title', 'Sin título').strip()
            url = r.get('url', '').strip()
            content = r.get('content', '').strip()
            engine = r.get('engine', '')
            engine_tag = f' `[{engine}]`' if engine else ''
            md.append(f'{i}. **[{title}]({url})**{engine_tag}')
            if content:
                md.append(f'   {content}\n')
            else:
                md.append('')
    print('\n'.join(md))
PYEOF
)

# Salida primaria por stdout
printf "%s\n" "$OUTPUT_TEXT"

# Volcado opcional a archivo si se especificó --output
if [ -n "$OUTPUT_FILE" ]; then
  mkdir -p "$(dirname "$OUTPUT_FILE")"
  if [ "$APPEND_MODE" = true ]; then
    printf "\n%s\n" "$OUTPUT_TEXT" >> "$OUTPUT_FILE"
  else
    printf "%s\n" "$OUTPUT_TEXT" > "$OUTPUT_FILE"
  fi
fi

exit 0
