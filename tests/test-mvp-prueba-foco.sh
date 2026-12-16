#!/usr/bin/env bash
set -uo pipefail
R=.agents/rules/global/mvp-focus-redirect.md
for needle in "Prueba de foco" "resultado visible o facturable" "próxima validación" "versión mínima" "idea-inbox" "seguridad" "pérdida de datos" "qué retrasa"; do
  grep -q "$needle" "$R" || { echo "FAIL falta: $needle"; exit 1; }
done
echo "PASS=1 FAIL=0"
