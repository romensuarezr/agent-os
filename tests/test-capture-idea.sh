#!/usr/bin/env bash
set -uo pipefail
R="$(mktemp -d)"; git -C "$R" init -q -b main
mkdir -p "$R/templates/workflows" "$R/scripts/agent"
cp templates/workflows/idea.md "$R/templates/workflows/"
cp scripts/agent/capture-idea.sh "$R/scripts/agent/"
OUT="$(cd "$R" && bash scripts/agent/capture-idea.sh --title "Idea | prueba & más" --context "Contexto de prueba")"
[ -f "$OUT" ] && grep -q "Idea | prueba & más" "$OUT" && echo "PASS=1 FAIL=0" || { echo "PASS=0 FAIL=1"; exit 1; }
