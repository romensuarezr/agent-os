#!/usr/bin/env bash
# test-git-gardener.sh — T-298 criterio 8: propuesta de ramas mergeadas.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"; mkdir -p "$R"
git -C "$R" init -q -b main; git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
echo base > "$R/file.txt"; git -C "$R" add -A; git -C "$R" commit -qm base
git -C "$R" checkout -qb feat/mergeada; echo x > "$R/x.txt"; git -C "$R" add -A; git -C "$R" commit -qm x
git -C "$R" checkout -q main; git -C "$R" merge -q --no-ff feat/mergeada -m merge
git -C "$R" checkout -qb feat/activa; echo y > "$R/y.txt"; git -C "$R" add -A; git -C "$R" commit -qm y
git -C "$R" checkout -q main
git -C "$R" worktree add -q "$TMP/repo-wt" feat/activa
OUT="$(bash "$ROOT/scripts/agent/git-gardener.sh" --root "$R" --dry-run)"
echo "$OUT" | grep -q '"rama": "feat/mergeada"' || { echo "FAIL mergeada no propuesta: $OUT"; exit 1; }
echo "$OUT" | grep -q '"dry_run": true' || { echo "FAIL dry-run: $OUT"; exit 1; }
git -C "$R" rev-parse --verify feat/mergeada >/dev/null || { echo "FAIL dry-run borró"; exit 1; }
echo "PASS propuesta dry-run sin borrar"
if echo "$OUT" | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if any(p["rama"]=="feat/activa" for p in d["propuestas"]) else 1)'; then
  echo "FAIL rama activa propuesta"; exit 1
fi
echo "PASS rama activa con worktree jamás propuesta"
OUT="$(bash "$ROOT/scripts/agent/git-gardener.sh" --root "$R" --confirm-delete)"
if git -C "$R" rev-parse --verify feat/mergeada >/dev/null 2>&1; then echo "FAIL no borró confirmada"; exit 1; fi
git -C "$R" rev-parse --verify feat/activa >/dev/null || { echo "FAIL borró activa"; exit 1; }
echo "PASS borrado confirmado solo mergeadas"
# La skill nombra el comando determinista
grep -q 'scripts/agent/git-gardener.sh --dry-run' "$ROOT/.agents/skills/git-gardener/SKILL.md" \
  || { echo "FAIL skill sin comando"; exit 1; }
echo "PASS skill git-gardener nombra el script"
echo "OK test-git-gardener"
