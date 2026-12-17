#!/usr/bin/env bash
# tests/test-arranque-unico.sh — T-297: planificación y arranque únicos.
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
SS="$ROOT_DIR/.agents/workflows/session-start.md"
DISP="$ROOT_DIR/scripts/agent/opencode-dispatch.sh"

grep -q "Catálogo único de scripts de arranque" "$SS" \
  && ok "T1 catálogo de scripts en un sitio" || ko "T1"
[ "$(grep -c 'sprint-step.sh digest' "$SS")" -ge 1 ] \
  && grep -q "No leer" "$SS" && ok "T2 arranque por digest, sin lectura completa" || ko "T2"
grep -q "planificación única" "$DISP" && grep -q 'Caja de archivos.*Caja de archivos' "$DISP" \
  && ok "T3 un solo plan inyectado al worker" || ko "T3"
# Denylist: una sola fuente en el repo
COUNT=$(find "$ROOT_DIR/.agents" -name "*denylist*" -type f | wc -l)
[ "$COUNT" -eq 1 ] && ok "T4 denylist en fuente única" || ko "T4 count=$COUNT"
# install/sync no redefinen la denylist: la referencian
! grep -q "excluded:" "$ROOT_DIR/scripts/agent/install.sh" \
  && ok "T5 install no redefine denylist" || ko "T5"
# Deliberación que bloquea: SIN_REVISOR en la norma canónica
grep -q "SIN_REVISOR.*bloquea" "$ROOT_DIR/.agents/skills/orchestrator/SKILL.md" \
  && ok "T6 deliberación bloqueante o no se paga" || ko "T6"

echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
