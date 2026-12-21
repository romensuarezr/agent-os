#!/usr/bin/env bash
# test-sync-worktree.sh — --commit no toca el checkout del operador.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
git init -q --bare "$TMP/origin.git"
git clone -q "$TMP/origin.git" "$TMP/sat" 2>/dev/null
cd "$TMP/sat"; git config user.email t@t; git config user.name T
git checkout -q -b main; echo hola > README.md; git add -A; git commit -qm base
git push -q origin main
echo suciedad > sucio.txt
ANTES_RAMA=$(git branch --show-current); ANTES_HEAD=$(git rev-parse HEAD)
ANTES_STATUS=$(git status --porcelain)
bash "$ROOT/scripts/agent/sync.sh" --skip-customized --commit "$TMP/sat" > "$TMP/out.log" 2>&1 || true
[ "$(git branch --show-current)" = "$ANTES_RAMA" ] || { echo "FAIL rama cambió"; cat "$TMP/out.log"; exit 1; }
[ "$(git rev-parse HEAD)" = "$ANTES_HEAD" ] || { echo "FAIL head cambió"; exit 1; }
[ "$(git status --porcelain)" = "$ANTES_STATUS" ] || { echo "FAIL suciedad cambió"; git status --porcelain; exit 1; }
git branch --list 'sync/core-*' | grep -q sync || { echo "FAIL sin rama sync"; cat "$TMP/out.log"; exit 1; }
echo "OK test-sync-worktree"
