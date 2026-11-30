#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/bytebox.sh — Agent OS
# Cliente CLI determinista para la gestión soberana de snippets, comandos CLI
# y recetas operativas en ByteBox ($0 tokens).
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

if [ -f "$SCRIPT_DIR/lib/cli-help.sh" ]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/lib/cli-help.sh"
fi

show_usage() {
  if command -v show_help >/dev/null 2>&1; then
    show_help "bytebox.sh" \
      "bash scripts/agent/bytebox.sh <subcomando> [opciones]" \
      "Cliente CLI determinista para interactuar con la instancia soberana de ByteBox en la flota." \
      "save                      Guarda un snippet, comando o nota en ByteBox" \
      "get <ID>                  Recupera los detalles de una tarjeta por ID" \
      "list                      Lista tarjetas existentes en la instancia" \
      "search <TERMINO>          Busca tarjetas por término en título, contenido o tags" \
      "--url <URL>               URL base de ByteBox (o variable BYTEBOX_URL)" \
      "--token <TOKEN>           Token de autenticación Bearer (o variable BYTEBOX_API_KEY)" \
      "--json                    Emite la salida estructurada en formato JSON" \
      "-h, --help                Muestra esta ayuda" \
      "ejemplo: bash scripts/agent/bytebox.sh save --title \"Despliegue VPS\" --type command --content \"docker compose up -d\" --tags \"docker,vps\"" \
      "ejemplo: bash scripts/agent/bytebox.sh list --json" \
      "ejemplo: bash scripts/agent/bytebox.sh search coolify"
  else
    cat <<EOF
Uso: bash scripts/agent/bytebox.sh <subcomando> [opciones]

Subcomandos:
  save                      Guarda una tarjeta (snippet/command/note)
  get <ID>                  Recupera una tarjeta por ID
  list                      Lista tarjetas
  search <TERMINO>          Busca tarjetas

Opciones generales:
  --url <URL>               URL base de ByteBox
  --token <TOKEN>           Bearer token opcional
  --json                    Salida en formato JSON
  -h, --help                Muestra ayuda
EOF
  fi
}

resolve_bytebox_url() {
  if [ -n "${BYTEBOX_URL:-}" ]; then
    echo "$BYTEBOX_URL"
    return 0
  fi

  # Buscar en fleet.yaml, fleet.example.yaml
  local resolved=""
  resolved=$(python3 - <<'PYEOF' 2>/dev/null || true
import sys, os, yaml

candidates = [
    ".agents/config/fleet.yaml",
    "config/fleet.yaml",
    ".agents/config/fleet.example.yaml"
]

for rel in candidates:
    if os.path.exists(rel):
        try:
            with open(rel, "r", encoding="utf-8") as f:
                data = yaml.safe_load(f)
            if not isinstance(data, dict):
                continue
            # 1. Buscar en nodes.<node>.services.bytebox.url
            nodes = data.get("nodes", {})
            if isinstance(nodes, dict):
                for node_name, node_val in nodes.items():
                    if isinstance(node_val, dict):
                        services = node_val.get("services", {})
                        if isinstance(services, dict) and "bytebox" in services:
                            bb = services["bytebox"]
                            if isinstance(bb, dict) and bb.get("url"):
                                print(bb["url"].strip())
                                sys.exit(0)
            # 2. Buscar en services.bytebox.url
            services = data.get("services", {})
            if isinstance(services, dict) and "bytebox" in services:
                bb = services["bytebox"]
                if isinstance(bb, dict) and bb.get("url"):
                    print(bb["url"].strip())
                    sys.exit(0)
        except Exception:
            pass
PYEOF
)

  if [ -n "$resolved" ]; then
    echo "$resolved"
  else
    echo "http://localhost:1334"
  fi
}

# Parámetros globales
TARGET_URL=""
AUTH_TOKEN="${BYTEBOX_API_KEY:-}"
OUTPUT_JSON=false
SUBCOMMAND=""
REMAINING_ARGS=()

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      show_usage
      exit 0
      ;;
    --url)
      TARGET_URL="$2"
      shift 2
      ;;
    --token)
      AUTH_TOKEN="$2"
      shift 2
      ;;
    --json)
      OUTPUT_JSON=true
      shift
      ;;
    save|get|list|search)
      if [ -z "$SUBCOMMAND" ]; then
        SUBCOMMAND="$1"
      else
        REMAINING_ARGS+=("$1")
      fi
      shift
      ;;
    *)
      REMAINING_ARGS+=("$1")
      shift
      ;;
  esac
done

if [ -z "$SUBCOMMAND" ]; then
  show_usage
  exit 1
fi

BASE_URL="${TARGET_URL:-$(resolve_bytebox_url)}"
BASE_URL="${BASE_URL%/}"

make_request() {
  local method="$1"
  local endpoint="$2"
  local data="${3:-}"

  local auth_header=()
  if [ -n "$AUTH_TOKEN" ]; then
    auth_header=(-H "Authorization: Bearer $AUTH_TOKEN")
  fi

  local res_file
  res_file="$(mktemp)"

  local http_code
  if [ -n "$data" ]; then
    http_code=$(curl -sS -X "$method" \
      "${auth_header[@]}" \
      -H "Content-Type: application/json" \
      -H "Accept: application/json" \
      --connect-timeout 5 \
      --max-time 15 \
      -d "$data" \
      -w "%{http_code}" \
      -o "$res_file" \
      "$BASE_URL$endpoint" 2>/dev/null || echo "000")
  else
    http_code=$(curl -sS -X "$method" \
      "${auth_header[@]}" \
      -H "Accept: application/json" \
      --connect-timeout 5 \
      --max-time 15 \
      -w "%{http_code}" \
      -o "$res_file" \
      "$BASE_URL$endpoint" 2>/dev/null || echo "000")
  fi

  local body
  body="$(cat "$res_file" 2>/dev/null || true)"
  rm -f "$res_file"

  if [ "$http_code" = "000" ]; then
    if [ "$OUTPUT_JSON" = true ]; then
      printf '{"error":"unreachable","message":"No se pudo conectar a ByteBox en %s","http_code":0}\n' "$BASE_URL" >&2
    else
      echo "❌ Error: No se pudo conectar a la instancia de ByteBox en $BASE_URL" >&2
    fi
    return 1
  fi

  if [ "$http_code" -ge 400 ]; then
    if [ "$OUTPUT_JSON" = true ]; then
      if python3 -c "import json, sys; json.loads(sys.stdin.read())" <<<"$body" 2>/dev/null; then
        echo "$body" >&2
      else
        printf '{"error":"http_error","http_code":%d,"message":%s}\n' "$http_code" "$(python3 -c 'import json, sys; print(json.dumps(sys.stdin.read()))' <<<"$body")" >&2
      fi
    else
      echo "❌ Error HTTP $http_code desde ByteBox ($BASE_URL$endpoint):" >&2
      echo "$body" >&2
    fi
    return 1
  fi

  echo "$body"
  return 0
}

case "$SUBCOMMAND" in
  save)
    CARD_TITLE=""
    CARD_CONTENT=""
    CARD_TYPE="snippet"
    CARD_DESC=""
    CARD_TAGS=""
    CARD_CAT=""

    idx=0
    while [ $idx -lt ${#REMAINING_ARGS[@]} ]; do
      arg="${REMAINING_ARGS[$idx]}"
      case "$arg" in
        --title)
          idx=$((idx + 1))
          CARD_TITLE="${REMAINING_ARGS[$idx]:-}"
          ;;
        --content)
          idx=$((idx + 1))
          CARD_CONTENT="${REMAINING_ARGS[$idx]:-}"
          ;;
        --type)
          idx=$((idx + 1))
          CARD_TYPE="${REMAINING_ARGS[$idx]:-snippet}"
          ;;
        --desc|--description)
          idx=$((idx + 1))
          CARD_DESC="${REMAINING_ARGS[$idx]:-}"
          ;;
        --tags)
          idx=$((idx + 1))
          CARD_TAGS="${REMAINING_ARGS[$idx]:-}"
          ;;
        --category|--category-id)
          idx=$((idx + 1))
          CARD_CAT="${REMAINING_ARGS[$idx]:-}"
          ;;
      esac
      idx=$((idx + 1))
    done

    # Si content es "-" o está vacío y no hay tty, leer de stdin
    if [ "$CARD_CONTENT" = "-" ] || [ -z "$CARD_CONTENT" ]; then
      if [ ! -t 0 ]; then
        CARD_CONTENT="$(cat)"
      fi
    fi

    if [ -z "$CARD_TITLE" ]; then
      echo "❌ Error: --title es requerido para guardar una tarjeta." >&2
      exit 1
    fi

    if [ -z "$CARD_CONTENT" ]; then
      echo "❌ Error: --content (o contenido por stdin) es requerido." >&2
      exit 1
    fi

    PAYLOAD=$(python3 - "$CARD_TITLE" "$CARD_TYPE" "$CARD_CONTENT" "$CARD_DESC" "$CARD_TAGS" "$CARD_CAT" <<'PYEOF'
import sys, json

title = sys.argv[1]
ctype = sys.argv[2]
content = sys.argv[3]
desc = sys.argv[4]
tags_str = sys.argv[5]
category = sys.argv[6]

tags_list = [t.strip() for t in tags_str.split(",") if t.strip()] if tags_str else []

data = {
    "title": title,
    "type": ctype,
    "content": content,
    "description": desc,
    "tags": tags_list
}
if category:
    data["categoryId"] = category

print(json.dumps(data, ensure_ascii=False))
PYEOF
)

    RESPONSE=$(make_request "POST" "/api/cards" "$PAYLOAD") || exit 1

    if [ "$OUTPUT_JSON" = true ]; then
      echo "$RESPONSE"
    else
      echo "✅ Tarjeta guardada correctamente en ByteBox ($BASE_URL):"
      python3 - <<'PYEOF' <<<"$RESPONSE"
import sys, json
try:
    card = json.loads(sys.stdin.read())
    cid = card.get("id") or card.get("_id") or "N/A"
    title = card.get("title", "")
    ctype = card.get("type", "")
    print(f"   ID:    {cid}")
    print(f"   Title: {title} [{ctype}]")
except Exception:
    print("   Respuesta recibida.")
PYEOF
    fi
    ;;

  get)
    CARD_ID="${REMAINING_ARGS[0]:-}"
    if [ -z "$CARD_ID" ]; then
      echo "❌ Error: Se requiere especificar el ID de la tarjeta. Uso: bytebox.sh get <ID>" >&2
      exit 1
    fi

    RESPONSE=$(make_request "GET" "/api/cards/$CARD_ID") || exit 1

    if [ "$OUTPUT_JSON" = true ]; then
      echo "$RESPONSE"
    else
      python3 - <<'PYEOF' <<<"$RESPONSE"
import sys, json
try:
    card = json.loads(sys.stdin.read())
    print(f"📌 {card.get('title', 'Sin título')} [{card.get('type', 'snippet')}] (ID: {card.get('id', 'N/A')})")
    if card.get("description"):
        print(f"   Descripción: {card['description']}")
    if card.get("tags"):
        print(f"   Tags:        {', '.join(card['tags'])}")
    print("--- Contenido ---")
    print(card.get("content", ""))
except Exception:
    print(sys.stdin.read())
PYEOF
    fi
    ;;

  list)
    RESPONSE=$(make_request "GET" "/api/cards") || exit 1

    if [ "$OUTPUT_JSON" = true ]; then
      echo "$RESPONSE"
    else
      python3 - <<'PYEOF' <<<"$RESPONSE"
import sys, json
try:
    cards = json.loads(sys.stdin.read())
    if isinstance(cards, dict) and "cards" in cards:
        cards = cards["cards"]
    if not isinstance(cards, list):
        print("Respuesta no estructurada como lista.")
        sys.exit(0)
    print(f"📋 Total de tarjetas en ByteBox: {len(cards)}")
    for c in cards:
        cid = c.get("id") or c.get("_id") or "N/A"
        title = c.get("title", "Sin título")
        ctype = c.get("type", "snippet")
        tags = f" [{', '.join(c.get('tags', []))}]" if c.get("tags") else ""
        print(f"  • [{ctype}] {cid}: {title}{tags}")
except Exception:
    print(sys.stdin.read())
PYEOF
    fi
    ;;

  search)
    QUERY="${REMAINING_ARGS[0]:-}"
    if [ -z "$QUERY" ]; then
      echo "❌ Error: Se requiere un término de búsqueda. Uso: bytebox.sh search <TERMINO>" >&2
      exit 1
    fi

    # Obtener todas las tarjetas y filtrar localmente de forma determinista
    RESPONSE=$(make_request "GET" "/api/cards") || exit 1

    FILTERED=$(python3 - "$QUERY" <<'PYEOF' <<<"$RESPONSE"
import sys, json

query = sys.argv[1].lower()
try:
    raw = sys.stdin.read()
    cards = json.loads(raw)
    if isinstance(cards, dict) and "cards" in cards:
        cards = cards["cards"]
    if not isinstance(cards, list):
        print("[]")
        sys.exit(0)

    matched = []
    for c in cards:
        title = str(c.get("title", "")).lower()
        desc = str(c.get("description", "")).lower()
        content = str(c.get("content", "")).lower()
        tags = [str(t).lower() for t in c.get("tags", [])]

        if query in title or query in desc or query in content or any(query in t for t in tags):
            matched.append(c)

    print(json.dumps(matched, ensure_ascii=False))
except Exception:
    print("[]")
PYEOF
)

    if [ "$OUTPUT_JSON" = true ]; then
      echo "$FILTERED"
    else
      python3 - "$QUERY" <<'PYEOF' <<<"$FILTERED"
import sys, json
query = sys.argv[1]
try:
    cards = json.loads(sys.stdin.read())
    print(f"🔍 Resultados para '{query}' ({len(cards)} encontrados):")
    for c in cards:
        cid = c.get("id") or c.get("_id") or "N/A"
        title = c.get("title", "Sin título")
        ctype = c.get("type", "snippet")
        tags = f" [{', '.join(c.get('tags', []))}]" if c.get("tags") else ""
        print(f"  • [{ctype}] {cid}: {title}{tags}")
except Exception:
    print("Error al procesar resultados.")
PYEOF
    fi
    ;;
esac
