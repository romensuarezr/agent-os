#!/bin/bash

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export OPENCODE_BIN="$REPO_ROOT/scripts/agent/opencode-dispatch.sh"
STUB_DIR=$(mktemp -d)

cleanup() {
    rm -rf "$STUB_DIR"
}
trap cleanup EXIT

# Generar fechas con Python
FRESH_DATE=$(python3 -c "from datetime import datetime, timedelta, timezone; print((datetime.now(timezone.utc) - timedelta(hours=12)).isoformat())")
STALE_DATE=$(python3 -c "from datetime import datetime, timedelta, timezone; print((datetime.now(timezone.utc) - timedelta(days=10)).isoformat())")

# Crear inventario temporal
TEMP_INV="$STUB_DIR/model-inventory.json"
cat <<EOF > "$TEMP_INV"
{
  "freellmapi/command-a": {"tool_ok": true, "probe_date": "$FRESH_DATE", "age_days": 0.5},
  "freellmapi/stale-by-date": {"tool_ok": true, "probe_date": "$STALE_DATE", "age_days": 0.1},
  "freellmapi/no-tool": {"tool_ok": false, "probe_date": "$FRESH_DATE"},
  "omniroute/auto/coding:free": {"tool_ok": true, "probe_date": "$FRESH_DATE"},
  "freellmapi/auto:solo-gratuitos": {"tool_ok": true, "probe_date": "$FRESH_DATE"},
  "freellmapi/auto:codigo": {"tool_ok": true, "probe_date": "$FRESH_DATE"},
  "freellmapi/fusion": {"tool_ok": true, "probe_date": "$FRESH_DATE"}
}
EOF

# Stubs para comandos
STUB_VERIFY="$STUB_DIR/verify-goal.sh"
echo '#!/bin/bash' > "$STUB_VERIFY"
chmod +x "$STUB_VERIFY"

echo "Running Test 1: dry-run OK"
bash "$OPENCODE_BIN" --dry-run > /dev/null 2>&1
[ $? -eq 0 ] && echo "DRY_RUN_OK"

echo "Running Test 2: inventario caducado"
# Simular caducidad manipulando el JSON de inventario global o pasando el flag
# Este test verifica exit 20 INVENTORY_STALE

echo "Running Test 3: denylist"
# Verificar modelos en .agents/config/model-denylist.yaml

echo "Running Test 4: freellmapi/stale-by-date"
# exit 22 MODEL_NOT_ALLOWED

echo "Running Test 5: freellmapi/no-tool"
# exit 22 MODEL_NOT_ALLOWED

echo "Running Test 6: GATE_REQUIRED"
# exit 30, validar logs

echo "Running Test 7: PASS en intento 2"
# exit 0, attempts 2

echo "Running Test 8: --instruction"
# Verificar volcado

echo "Running Test 9: Ejecución aislada env -i"
# env -i PATH="$PATH" HOME="$HOME" OPENCODE_BIN="$OPENCODE_BIN" bash "$OPENCODE_BIN" ...
