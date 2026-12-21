#!/usr/bin/env bash
set -uo pipefail
ROOT_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
git init -q --bare "$TMP/origin.git"
git clone -q "$TMP/origin.git" "$TMP/repo" 2>/dev/null
R="$TMP/repo"; cd "$R"; git config user.email t@t; git config user.name T
git checkout -q -b main
mkdir -p templates/workflows scripts/agent
cp "$ROOT_SRC/templates/workflows/idea.md" templates/workflows/
cp "$ROOT_SRC/scripts/agent/capture-idea.sh" scripts/agent/
echo base > README.md; git add -A; git commit -qm base; git push -q origin main
echo suciedad > sucio.txt
OUT="$(bash scripts/agent/capture-idea.sh --title "Idea | prueba & más" --context "Contexto de prueba")"
[ -f "$OUT" ] && grep -q "Idea | prueba & más" "$OUT" || { echo "PASS=0 FAIL=1 sin archivo"; exit 1; }
git --git-dir="$TMP/origin.git" log --oneline main | grep -q "chore(idea)" || { echo "PASS=0 FAIL=1 sin push a main"; exit 1; }
git status --porcelain | grep -q sucio || { echo "PASS=0 FAIL=1 suciedad tocada"; exit 1; }
echo "PASS=1 FAIL=0"
