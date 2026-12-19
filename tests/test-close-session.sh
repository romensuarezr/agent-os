#!/usr/bin/env bash
# test-close-session.sh — T-298 criterio 6: árbol limpio o clasificado.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"; mkdir -p "$R/scripts" "$R/.agents/context"
git -C "$R" init -q -b main; git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
echo base > "$R/file.txt"; git -C "$R" add -A; git -C "$R" commit -qm base
OUT="$(bash "$ROOT/scripts/agent/close-session.sh" --root "$R" --clean-tree)"
echo "$OUT" | grep -q '"arbol_limpio": true' || { echo "FAIL limpio: $OUT"; exit 1; }
echo "PASS árbol limpio"
echo x > "$R/scripts/nuevo.sh"; echo y > "$R/nota.txt"; echo z >> "$R/file.txt"
echo '{}' > "$R/.agents/context/sprint-ledger.jsonl"
OUT="$(bash "$ROOT/scripts/agent/close-session.sh" --root "$R" --clean-tree)"
for clase in implementacion_sin_commitear sin_trackear modificado ledger; do
  echo "$OUT" | grep -q "\"clase\": \"$clase\"" || { echo "FAIL falta clase $clase: $OUT"; exit 1; }
done
echo "$OUT" | grep -q '"cierre": "clasificado"' || { echo "FAIL cierre: $OUT"; exit 1; }
echo "PASS árbol sucio clasificado por clase"
echo "OK test-close-session"
