#!/usr/bin/env bash
# Activo del manifiesto ausente en el satélite => NO CONFORME.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/.agents/rules" "$TMP/.agents/workflows" "$TMP/.agents/skills" "$TMP/.agents/profiles" "$TMP/.agents/config" "$TMP/.agents/context" "$TMP/scripts/agent/lib"
printf '[active]\n.agents/rules/global/coordinator-boot.md\nscripts/agent/derive-lanes.py\nscripts/agent/assets-manifest.txt\n' > "$TMP/.agents/context/assets-manifest.txt"
touch "$TMP/.agents/rules/coordinator-boot.md"
printf '#!/usr/bin/env bash\ntrue\n' > "$TMP/scripts/agent/x.sh"; chmod +x "$TMP/scripts/agent/x.sh"
out="$(bash "$ROOT/scripts/agent/audit-child.sh" --path "$TMP" 2>&1)"; code=$?
echo "$out" | grep -q "derive-lanes.py" || { echo "FAIL: no nombra el activo ausente"; exit 1; }
[ "$code" -ne 0 ] || { echo "FAIL: exit 0 con activo ausente"; exit 1; }
touch "$TMP/scripts/agent/derive-lanes.py"
out="$(bash "$ROOT/scripts/agent/audit-child.sh" --path "$TMP" 2>&1)"
echo "$out" | grep -q "Todos los activos del manifiesto presentes" || { echo "FAIL: completo no pasa"; echo "$out"; exit 1; }
echo "OK test-audit-child-manifest"
