#!/usr/bin/env bash
# capture-idea.sh — captura determinista de ideas a docs/idea-inbox/
# Uso: capture-idea.sh --title "..." --context "..." [--origin "..."] [--complexity S|M|L] [--risk "..."]
set -euo pipefail
TITLE="" CONTEXT="" ORIGIN="Operador" COMPLEXITY="M" RISK="Por evaluar"
while [ $# -gt 0 ]; do case "$1" in
  --title) TITLE="$2"; shift 2;;
  --context) CONTEXT="$2"; shift 2;;
  --origin) ORIGIN="$2"; shift 2;;
  --complexity) COMPLEXITY="$2"; shift 2;;
  --risk) RISK="$2"; shift 2;;
  *) echo "arg desconocido: $1" >&2; exit 2;;
esac; done
[ -n "$TITLE" ] && [ -n "$CONTEXT" ] || { echo "faltan --title/--context" >&2; exit 2; }
ROOT="$(git rev-parse --show-toplevel)"
FECHA="$(date +%F)"
SLUG="$(printf '%s' "$TITLE" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g;s/^-+|-+$//g' | cut -c1-60)"
DEST="$ROOT/docs/idea-inbox/$FECHA-$SLUG.md"
[ ! -e "$DEST" ] || { echo "ya existe: $DEST" >&2; exit 1; }
mkdir -p "$ROOT/docs/idea-inbox"
sed -e "s|{{TITULO}}|$TITLE|g" -e "s|{{FECHA}}|$FECHA|g" -e "s|{{ORIGEN}}|$ORIGIN|g" \
    -e "s|{{CONTEXTO}}|$CONTEXT|g" -e "s|{{COMPLEJIDAD}}|$COMPLEXITY|g" -e "s|{{RIESGO}}|$RISK|g" \
    "$ROOT/templates/workflows/idea.md" > "$DEST"
echo "$DEST"
