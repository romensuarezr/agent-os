#!/usr/bin/env bash
# test-coolify-alias.sh — COOLIFY_API_KEY (nombre en Infisical) aceptado y
# filtro list --name, con curl falso.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/curl" <<'EOF'
#!/usr/bin/env bash
echo '[{"uuid":"u1","name":"n8n","status":"running","fqdn":"-"},{"uuid":"u2","name":"ghost","status":"running","fqdn":"-"}]'
EOF
chmod +x "$TMP/curl"
OUT="$(PATH="$TMP:$PATH" COOLIFY_BASE_URL="http://example.invalid/api/v1" \
  COOLIFY_API_KEY="token-de-prueba" \
  bash "$ROOT/scripts/ops/coolify.sh" list --json --name n8n)"
echo "$OUT" | jq -e 'length==1 and .[0].uuid=="u1"' >/dev/null
grep -q 'Agencia_IA' "$ROOT/.agents/skills/infisical-secrets/SKILL.md" && { echo "FAIL: literal de flota en skill"; exit 1; }
echo "OK test-coolify-alias"
