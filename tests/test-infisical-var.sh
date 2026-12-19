#!/usr/bin/env bash
# test-infisical-var.sh — orquestación set/propagación/verificación con
# binarios falsos; el valor no aparece en ninguna salida.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/nodo"
cat > "$TMP/secrets-fake.sh" <<'EOF'
#!/usr/bin/env bash
cat > "$TMP_VAULT"  # valor por stdin a la bóveda falsa
echo '{"status":"ok"}'
EOF
cat > "$TMP/materialize-fake.sh" <<'EOF'
#!/usr/bin/env bash
printf 'API_URL_EJEMPLO=%s\n' "$(cat "$TMP_VAULT")" > "$TMP_ENV"
echo '{"status":"ok"}'
EOF
sed -i "s|\$TMP_VAULT|$TMP/vault|g" "$TMP/secrets-fake.sh"
sed -i "s|\$TMP_VAULT|$TMP/vault|g; s|\$TMP_ENV|$TMP/nodo/.env|g" "$TMP/materialize-fake.sh"
OUT="$(printf 'valor-secreto-de-prueba' | AGENT_OS_SKIP_HEALTH=1 \
  AGENT_OS_SECRETS_BIN="$TMP/secrets-fake.sh" \
  AGENT_OS_MATERIALIZE_BIN="$TMP/materialize-fake.sh" \
  bash "$ROOT/scripts/agent/infisical-var.sh" set API_URL_EJEMPLO \
    --node nodo-ejemplo --env-file "$TMP/nodo/.env" --stdin)"
printf '%s\n' "$OUT"
case "$OUT" in *valor-secreto*) echo "FAIL: valor en salida"; exit 1;; esac
python3 -c "import json,sys; d=json.loads(sys.argv[1]); assert d['status']=='ok' and d['presente_en_destino'] and len(d['sha256_truncado'])==12, d" "$OUT"
# Valor en argv rechazado
if bash "$ROOT/scripts/agent/infisical-var.sh" set X --env-file "$TMP/nodo/.env" --stdin valor 2>/dev/null; then
  echo "FAIL: valor en argv aceptado"; exit 1
fi
# Endpoint caído para antes de tocar credenciales
if printf 'x' | INFISICAL_API_URL="http://127.0.0.1:9/api" \
  AGENT_OS_SECRETS_BIN="$TMP/secrets-fake.sh" \
  bash "$ROOT/scripts/agent/infisical-var.sh" set X --env-file "$TMP/nodo/.env" --stdin >/dev/null 2>&1; then
  echo "FAIL: endpoint caído no paró"; exit 1
fi
echo "OK test-infisical-var"
