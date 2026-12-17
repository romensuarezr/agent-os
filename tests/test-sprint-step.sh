#!/usr/bin/env bash
# tests/test-sprint-step.sh — T-294
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
STEP="$ROOT_DIR/scripts/agent/sprint-step.sh"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
git init -q -b main "$TMP/r"; cd "$TMP/r"
git config user.email t@t; git config user.name t
mkdir -p .agents/config .agents/context
cp "$ROOT_DIR/.agents/config/routing-policy.yaml" .agents/config/
echo a > a; git add -A; git commit -qm base

# T1: model-auto devuelve modelo concreto, no router
OUT=$(bash "$STEP" model-auto code); RC=$?
[ "$RC" -eq 0 ] && echo "$OUT" | grep -q '"model"' && ! echo "$OUT" | grep -q '/auto' \
  && ok "T1 model-auto concreto" || ko "T1 $OUT"

# T2: dispatch rechaza router agregado
bash "$STEP" dispatch T-999 freellmapi/auto >/dev/null 2>&1
[ $? -ne 0 ] && ok "T2 router rechazado" || ko "T2"

# T3: guardia de rol aborta si el coordinador tocó registros
mkdir -p .agents/context; echo x > .agents/context/dispatched.jsonl
bash "$STEP" evaluate T-999 >/dev/null 2>&1
[ $? -ne 0 ] && ok "T3 guardia de rol aborta" || ko "T3"
rm -f .agents/context/dispatched.jsonl

# T4: cada transición escribe en el ledger
bash "$STEP" report >/dev/null 2>&1
[ -f .agents/context/sprint-ledger.jsonl ] && ok "T4 ledger de transiciones" || ko "T4"

echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
