#!/usr/bin/env bash
# tests/test-norm-consistency.sh — T-295: norma única, sin copias que la redefinan.
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
SS="$ROOT_DIR/.agents/workflows/session-start.md"
SP="$ROOT_DIR/.agents/workflows/sprint-planning.md"
SKILL="$ROOT_DIR/.agents/skills/orchestrator/SKILL.md"

# La norma direct vive en la skill; session-start no la fuerza por tamaño.
grep -q "SE FUERZA.*direct" "$SS" && ko "T1 session-start fuerza direct" \
  || ok "T1 session-start no fuerza direct"
grep -q "norma canónica en la skill \`orchestrator\`" "$SS" \
  && ok "T2 session-start referencia la norma canónica" || ko "T2"
# Arranque por digest, no lectura completa.
grep -q "sprint-step.sh digest" "$SS" && ok "T3 arranque por digest" || ko "T3"
grep -q "check-sprint.sh --next --json" "$SS" && ok "T4 siguiente tarea por extracto" || ko "T4"
# Planning materializa por script.
grep -q "materialize-sprint.sh" "$SP" && ok "T5 planning materializa por script" || ko "T5"
grep -q "derive-lanes.py" "$SP" && ok "T6 carriles derivados" || ko "T6"
# La skill canónica existe y declara transiciones.
grep -q "Transiciones por sprint-step.sh" "$SKILL" && ok "T7 skill canónica presente" || ko "T7"

grep -q "SIN_REVISOR.*bloquea" "$SKILL" && ok "T8 SIN_REVISOR bloquea en desatendido" || ko "T8"
echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
