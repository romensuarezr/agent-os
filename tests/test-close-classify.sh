#!/usr/bin/env bash
# test-close-classify.sh — T-298 criterio 13: implementación de agente
# parado clasificada y propuesta para borrar; borrado solo con confirmación.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"; mkdir -p "$R/scripts/agent"
git -C "$R" init -q -b main; git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
echo base > "$R/file.txt"; git -C "$R" add -A; git -C "$R" commit -qm base
echo resto > "$R/scripts/agent/session-start.sh"
OUT="$(bash "$ROOT/scripts/agent/close-session.sh" --root "$R" --propose-delete)"
echo "$OUT" | grep -q 'proponer borrar' || { echo "FAIL sin propuesta: $OUT"; exit 1; }
[ -f "$R/scripts/agent/session-start.sh" ] || { echo "FAIL borró sin confirmación"; exit 1; }
echo "PASS propuesta sin borrar"
if bash "$ROOT/scripts/agent/close-session.sh" --root "$R" --delete scripts/agent/session-start.sh >/dev/null 2>&1; then
  echo "FAIL delete sin confirmación aceptado"; exit 1
fi
[ -f "$R/scripts/agent/session-start.sh" ] || { echo "FAIL borró sin confirmación"; exit 1; }
OUT="$(bash "$ROOT/scripts/agent/close-session.sh" --root "$R" --delete scripts/agent/session-start.sh --confirm-delete)"
[ ! -e "$R/scripts/agent/session-start.sh" ] || { echo "FAIL no borró confirmado"; exit 1; }
echo "$OUT" | grep -q '"arbol_limpio": true' || { echo "FAIL no limpio tras borrar: $OUT"; exit 1; }
echo "PASS borrado solo con confirmación y árbol limpio"
echo "OK test-close-classify"
