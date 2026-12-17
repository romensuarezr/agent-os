#!/usr/bin/env bash
# check-inbox.sh — Detecta manifiestos pendientes en external-inbox/ e idea-inbox/
# Uso: bash scripts/agent/check-inbox.sh
# Salida: siempre exit 0 (no es bloqueante)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "check-inbox.sh" \
      "bash scripts/agent/check-inbox.sh" \
      "Detecta manifiestos pendientes en docs/external-inbox/ e ideas en docs/idea-inbox/." \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/check-inbox.sh"
  fi
done

for cmd in find grep sort xargs; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "❌ Error: Dependencia requerida '$cmd' no encontrada." >&2
    echo "💡 Guía: Instálala mediante: apt-get install -y $cmd (Linux) o brew install $cmd (macOS)." >&2
    exit 1
  }
done

# T-295: --json para que el orquestador no parsee texto libre.
for arg in "$@"; do
  if [ "$arg" = "--json" ]; then
    python3 - <<'PYEOF'
import glob, json, os
ext = sorted(f for f in glob.glob("docs/external-inbox/**/MANIFEST*.md", recursive=True)
             if "_archived" not in f and "TEMPLATE" not in f)
ideas = sorted(glob.glob("docs/idea-inbox/*.md"))
def title(f):
    for line in open(f, errors="ignore"):
        if line.startswith("#"):
            return line.strip("# ").strip()[:120]
    return ""
print(json.dumps({"status":"ok","step":"check-inbox",
  "external_total":len(ext),"ideas_total":len(ideas),
  "external":[{"path":f,"title":title(f)} for f in ext[:20]],
  "ideas":[{"path":f,"title":title(f)} for f in ideas[:20]]}, ensure_ascii=False))
PYEOF
    exit 0
  fi
done

EXTERNAL_DIR="docs/external-inbox"
IDEA_DIR="docs/idea-inbox"

echo "=== INBOX STATUS ==="

# --- external-inbox ---
# Solo archivos MANIFEST*.md, excluyendo _archived/ y TEMPLATE
ext_manifests=$(find "$EXTERNAL_DIR" -type f -name "MANIFEST*.md" 2>/dev/null \
  | grep -v "/_archived/" \
  | grep -v "TEMPLATE" \
  | sort)
ext_count=$(echo "$ext_manifests" | grep -c . 2>/dev/null || echo 0)
[ -z "$ext_manifests" ] && ext_count=0

if [ "$ext_count" -eq 0 ]; then
  echo "EXTERNAL_INBOX: vacío"
else
  echo "EXTERNAL_INBOX: $ext_count manifiesto(s)"
  echo "$ext_manifests" | while read -r f; do
    priority=$(grep -i "^## Prioridad" -A1 "$f" 2>/dev/null | tail -1 | xargs)
    if [ -n "$priority" ]; then
      echo "  → $f [Prioridad: $priority]"
    else
      echo "  → $f"
    fi
  done
fi

echo ""

# --- idea-inbox ---
ideas=$(find "$IDEA_DIR" -type f -name "*.md" 2>/dev/null | sort)
idea_count=$(echo "$ideas" | grep -c . 2>/dev/null || echo 0)
[ -z "$ideas" ] && idea_count=0

if [ "$idea_count" -eq 0 ]; then
  echo "IDEA_INBOX: vacío"
else
  echo "IDEA_INBOX: $idea_count archivo(s)"
  echo "$ideas" | while read -r f; do echo "  → $f"; done
fi