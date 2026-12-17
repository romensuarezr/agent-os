#!/usr/bin/env bash
# tests/test-ci-dedup.sh — T-296: CI sin duplicidad, salidas con consumidor.
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
CI="$ROOT_DIR/.github/workflows/ci.yml"
HY="$ROOT_DIR/.github/workflows/agent-os-hygiene.yml"

# T1 cancel-in-progress en ambos workflows
grep -q "cancel-in-progress: true" "$CI" && grep -q "cancel-in-progress: true" "$HY" \
  && ok "T1 cancel-in-progress" || ko "T1"
# T2 hygiene no repite en push a main lo acreditado en el PR
python3 - "$HY" <<'PY' && ok "T2 hygiene solo PR" || ko "T2"
import sys
text = open(sys.argv[1]).read()
on = text.split("jobs:")[0]
assert "pull_request:" in on and "push:" not in on, on
PY
# T3 ninguna suite corre dos veces entre jobs
DUP=0
grep -q "Run offline tests" "$HY" && DUP=1
[ "$(grep -c 'bash tests/validate-control-plane.sh' "$HY")" -gt 1 ] && DUP=1
grep -q '"tests/validate-control-plane.sh", "tests/ops' "$HY" && DUP=1
[ "$DUP" -eq 0 ] && ok "T3 sin duplicidad entre jobs" || ko "T3 duplicidad entre jobs"
# T4 worker sin skill del coordinador
OUT=$(bash "$ROOT_DIR/scripts/agent/opencode-dispatch.sh" --task-id T-296 \
  --model prov/modelo --instruction x --skill orchestrator --json 2>&1); RC=$?
[ "$RC" -eq 23 ] && echo "$OUT" | grep -q SKILL_COORDINATOR_FORBIDDEN \
  && ok "T4 worker sin skill orchestrator" || ko "T4 $OUT"
# T5 perfil coder en extracto y dedup de task file en el prompt
grep -q "PERFIL CODER (extracto)" "$ROOT_DIR/scripts/agent/opencode-dispatch.sh" \
  && grep -q 'INSTRUCTION.*Caja de archivos' "$ROOT_DIR/scripts/agent/opencode-dispatch.sh" \
  && ok "T5 perfil coder y dedup de contrato" || ko "T5"
# T6 model-auto --quiet: una línea sin escalera
TMPQ=$(mktemp -d); mkdir -p "$TMPQ/.agents/config"
cp "$ROOT_DIR/.agents/config/model-inventory.yaml" "$ROOT_DIR/.agents/config/routing-policy.yaml" \
   "$ROOT_DIR/.agents/config/model-denylist.yaml" "$TMPQ/.agents/config/" 2>/dev/null || true
OUT=$(cd "$TMPQ" && bash "$ROOT_DIR/scripts/agent/sprint-step.sh" model-auto code --quiet 2>/dev/null)
echo "$OUT" | grep -q '"model":' && ! echo "$OUT" | grep -q ladder \
  && ok "T6 model-auto --quiet" || ko "T6 $OUT"
rm -rf "$TMPQ"

grep -q "paths-ignore" "$HY" && ok "T7 filtro de paths" || ko "T7"
for f in sprint-ledger.jsonl dispatched.jsonl bypass-ledger.jsonl; do
  grep -rq "$f" "$ROOT_DIR/scripts/agent" || ko "T8 sin consumidor $f"
done
ok "T8 salidas con consumidor"
grep -q 'roadmap = os.path.join' "$ROOT_DIR/scripts/agent/check-sprint.sh" && ko "T9" || ok "T9 estados en un solo sitio"
echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
