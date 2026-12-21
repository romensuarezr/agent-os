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
python3 - "$ROOT/templates/workflows/idea.md" "$DEST" "$TITLE" "$FECHA" "$ORIGIN" "$CONTEXT" "$COMPLEXITY" "$RISK" <<'PYEOF'
import sys
tpl=open(sys.argv[1]).read()
vals=dict(zip(["{{TITULO}}","{{FECHA}}","{{ORIGEN}}","{{CONTEXTO}}","{{COMPLEJIDAD}}","{{RIESGO}}"],sys.argv[3:]))
for k,v in vals.items(): tpl=tpl.replace(k,v)
open(sys.argv[2],"w").write(tpl)
PYEOF
# Captura directa a main con guardas: solo este archivo, sin suciedad ajena
# en stage, escaneo de secretos y push. Si algo falla, la idea queda en disco
# y se reporta; nunca se commitea otra cosa.
REL="docs/idea-inbox/$FECHA-$SLUG.md"
if [ "$(git -C "$ROOT" branch --show-current)" != "main" ]; then
  echo "idea capturada sin commitear (no estás en main): $DEST" >&2; echo "$DEST"; exit 0
fi
if [ -n "$(git -C "$ROOT" diff --cached --name-only)" ]; then
  echo "idea capturada sin commitear (hay stage ajeno): $DEST" >&2; echo "$DEST"; exit 0
fi
if grep -Eqi '(api[_-]?key|password|secret|token)[[:space:]]*[:=][[:space:]]*[^[:space:]]{8,}' "$DEST"; then
  echo "idea capturada sin commitear (posible secreto): $DEST" >&2; echo "$DEST"; exit 0
fi
git -C "$ROOT" add -- "$REL"
git -C "$ROOT" commit -q -m "chore(idea): $TITLE" -- "$REL"
if git -C "$ROOT" push -q origin main 2>/dev/null; then
  echo "idea capturada y pusheada a main: $REL" >&2
else
  echo "idea commiteada en main local, push falló: $REL" >&2
fi
echo "$DEST"
