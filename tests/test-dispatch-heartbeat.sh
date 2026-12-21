#!/usr/bin/env bash
# test-dispatch-heartbeat.sh — latidos del despacho mientras el worker corre.
set -euo pipefail
export AGENT_OS_TEST_MODE=1
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FRESH=$(python3 -c "from datetime import datetime,timedelta,timezone; print((datetime.now(timezone.utc)-timedelta(hours=1)).isoformat())")
cat > "$TMP/inv.yaml" <<EOF
generated_at: "$FRESH"
providers:
  freellmapi:
    models:
      - id: command-a
        probe: {status: tool_ok, date: "$FRESH"}
EOF
echo 'excluded: []' > "$TMP/deny.yaml"
printf '#!/bin/bash\nsleep 3\nexit 0\n' > "$TMP/opencode-stub.sh"; chmod +x "$TMP/opencode-stub.sh"
printf '#!/bin/bash\necho %s\nexit 0\n' "'{\"status\":\"PASS\"}'" > "$TMP/verify.sh"; chmod +x "$TMP/verify.sh"
mkdir -p "$TMP/wt" "$TMP/logs"
OPENCODE_BIN="$TMP/opencode-stub.sh" VERIFY_GOAL_BIN="$TMP/verify.sh" \
  bash "$ROOT/scripts/agent/opencode-dispatch.sh" --task-id T-HB \
  --model freellmapi/command-a --instruction test --worktree "$TMP/wt" \
  --inventory "$TMP/inv.yaml" --denylist "$TMP/deny.yaml" \
  --log-dir "$TMP/logs" --heartbeat-seconds 1 --json \
  > "$TMP/out.json" 2> "$TMP/err.log"
grep -q '"heartbeat":true' "$TMP/err.log" || { echo "FAIL: sin latido"; cat "$TMP/err.log"; exit 1; }
python3 -c "import json; d=json.load(open('$TMP/out.json')); assert d['status']=='PASS', d"
# Apagado: sin latidos
OPENCODE_BIN="$TMP/opencode-stub.sh" VERIFY_GOAL_BIN="$TMP/verify.sh" \
  bash "$ROOT/scripts/agent/opencode-dispatch.sh" --task-id T-HB \
  --model freellmapi/command-a --instruction test --worktree "$TMP/wt" \
  --inventory "$TMP/inv.yaml" --denylist "$TMP/deny.yaml" \
  --log-dir "$TMP/logs" --heartbeat-seconds 0 --json \
  > "$TMP/out2.json" 2> "$TMP/err2.log"
grep -q '"heartbeat":true' "$TMP/err2.log" && { echo "FAIL: latido con 0"; exit 1; }
# Regresión: worker rápido no espera el intervalo completo
T0=$(date +%s)
OPENCODE_BIN="$TMP/opencode-stub.sh" VERIFY_GOAL_BIN="$TMP/verify.sh" \
  bash "$ROOT/scripts/agent/opencode-dispatch.sh" --task-id T-HB \
  --model freellmapi/command-a --instruction test --worktree "$TMP/wt" \
  --inventory "$TMP/inv.yaml" --denylist "$TMP/deny.yaml" \
  --log-dir "$TMP/logs" --heartbeat-seconds 30 --json > /dev/null 2>&1
[ $(( $(date +%s) - T0 )) -lt 10 ] || { echo "FAIL: despacho rápido esperó el latido"; exit 1; }
echo "OK test-dispatch-heartbeat"
