#!/usr/bin/env bash
# tests/test-sync.sh — T-292: sincronización honesta
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
SYNC="$ROOT_DIR/scripts/agent/sync.sh"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# T1: flags contradictorios abortan con 64
bash "$SYNC" --dry-run --commit "$TMP" >/dev/null 2>&1; [ $? -eq 64 ] && ok "T1 --dry-run+--commit aborta" || ko "T1"
bash "$SYNC" --force --skip-customized "$TMP" >/dev/null 2>&1; [ $? -eq 64 ] && ok "T1b --force+--skip-customized aborta" || ko "T1b"

# T2: personalización local omitida => exit 3 y last-sync sin avanzar
SAT="$TMP/sat"; mkdir -p "$SAT/.agents/rules" "$SAT/.agents/context"
echo "version: 0.0.0" > "$SAT/.agents/context/last-sync.md"
RULE=$(ls "$ROOT_DIR/.agents/rules/global/"*.md | head -1)
echo "personalización local" > "$SAT/.agents/rules/$(basename "$RULE")"
AGENT_OS_PATH="$ROOT_DIR" bash "$SYNC" --skip-customized "$SAT" >/dev/null 2>&1; RC=$?
[ "$RC" -eq 3 ] && ok "T2 exit parcial 3 con omisiones" || ko "T2 rc=$RC"
grep -q "version: 0.0.0" "$SAT/.agents/context/last-sync.md" && ok "T2 last-sync no avanzó" || ko "T2 last-sync avanzó"

# T3: --force sobrescribe con backup preventivo
AGENT_OS_PATH="$ROOT_DIR" bash "$SYNC" --force "$SAT" >/dev/null 2>&1; RC=$?
ls "$SAT/.agents/rules/"*.bak-sync-* >/dev/null 2>&1 && ok "T3 backup preventivo creado" || ko "T3 sin backup rc=$RC"

# T4: override declarado con path entre comillas se respeta incluso con --force
SAT2="$TMP/sat2"; mkdir -p "$SAT2/.agents/rules" "$SAT2/.agents/context" "$SAT2/.agents/config"
echo "version: 0.0.0" > "$SAT2/.agents/context/last-sync.md"
echo "LOCAL-OVERRIDE" > "$SAT2/.agents/rules/$(basename "$RULE")"
printf 'overrides:\n  - path: ".agents/rules/%s"\n    alcance: "satelite"\n' "$(basename "$RULE")" > "$SAT2/.agents/config/sync-overrides.yaml"
AGENT_OS_PATH="$ROOT_DIR" bash "$SYNC" --force "$SAT2" >/dev/null 2>&1; RC=$?
grep -q "LOCAL-OVERRIDE" "$SAT2/.agents/rules/$(basename "$RULE")" && ok "T4 override entre comillas respetado con --force" || ko "T4 override pisado rc=$RC"

echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
