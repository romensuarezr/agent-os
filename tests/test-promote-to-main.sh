#!/usr/bin/env bash
# test-promote-to-main.sh — T-298 criterio 7: vuelta a main con pull,
# sin reset duro sin declarar.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
git init -q --bare "$TMP/origin.git"
R="$TMP/repo"; git clone -q "$TMP/origin.git" "$R" 2>/dev/null
git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
git -C "$R" checkout -qb main; echo base > "$R/file.txt"; git -C "$R" add -A; git -C "$R" commit -qm base
git -C "$R" push -q -u origin main
# Otro clon avanza origin/main; el nuestro está en rama de tarea
O="$TMP/otro"; git clone -q "$TMP/origin.git" "$O"; git -C "$O" config user.email t@t.t; git -C "$O" config user.name t
git -C "$O" checkout -q main; echo nuevo > "$O/nuevo.txt"; git -C "$O" add -A; git -C "$O" commit -qm nuevo; git -C "$O" push -q
git -C "$R" checkout -qb feat/tarea
OUT="$(cd "$R" && bash "$ROOT/scripts/agent/promote-to-main.sh" --return-to-main --no-reset)"; RC=$?
[ "$RC" -eq 0 ] || { echo "FAIL rc=$RC: $OUT"; exit 1; }
[ "$(git -C "$R" rev-parse --abbrev-ref HEAD)" = "main" ] || { echo "FAIL no volvió a main"; exit 1; }
[ -f "$R/nuevo.txt" ] || { echo "FAIL pull no trajo el avance"; exit 1; }
echo "$OUT" | grep -q '"reset_duro": false' || { echo "FAIL sin declarar no-reset: $OUT"; exit 1; }
echo "PASS vuelta a main con pull sin reset"
# Divergencia: commit local en main + avance remoto = parada, sin reset
echo local > "$R/local.txt"; git -C "$R" add -A; git -C "$R" commit -qm local
echo otro > "$O/otro.txt"; git -C "$O" add -A; git -C "$O" commit -qm otro; git -C "$O" push -q
BEFORE="$(git -C "$R" rev-parse HEAD)"
if OUT="$(cd "$R" && bash "$ROOT/scripts/agent/promote-to-main.sh" --return-to-main --no-reset 2>&1)"; then
  echo "FAIL divergencia aceptada: $OUT"; exit 1
fi
echo "$OUT" | grep -q 'sin reset duro' || { echo "FAIL sin escalada: $OUT"; exit 1; }
[ "$(git -C "$R" rev-parse HEAD)" = "$BEFORE" ] || { echo "FAIL HEAD movido: reset encubierto"; exit 1; }
echo "PASS divergencia para y escala sin tocar HEAD"
echo "OK test-promote-to-main"
