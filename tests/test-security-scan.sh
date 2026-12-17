#!/usr/bin/env bash
# ==============================================================================
# tests/test-security-scan.sh — Suite determinista de security-scan.sh (T-257)
# ==============================================================================
# Valida:
#   1. NEXT_PUBLIC_*/VITE_* NO se marcan como secreto (0 bloqueantes).
#   2. Un secreto real hardcodeado SÍ bloquea (exit!=0 / CRITICAL).
#   3. Un asset compilado (.min.js, ruta /built/) se excluye (0 hallazgos).
#   4. Un innerHTML/XSS sin justificar SIGUE bloqueando.
# ==============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd -P)"
SCAN="$ROOT_DIR/scripts/agent/security-scan.sh"
chmod +x "$SCAN" 2>/dev/null || true

GREEN='\033[0;32m'; RED='\033[0;31m'; BLUE='\033[0;34m'; NC='\033[0m'
ERRORS=0; TESTS_RUN=0
log_pass() { echo -e "  ${GREEN}✅ PASS:${NC} $1"; TESTS_RUN=$((TESTS_RUN + 1)); }
log_fail() { echo -e "  ${RED}❌ FAIL:${NC} $1"; ERRORS=$((ERRORS + 1)); TESTS_RUN=$((TESTS_RUN + 1)); }

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo -e "${BLUE}======================================================${NC}"
echo -e "${BLUE}  SUITE DE PRUEBAS: SECURITY-SCAN (T-257)             ${NC}"
echo -e "${BLUE}======================================================${NC}"
echo ""

run_scan() { # $1=fixture_dir ; sets RC, OUT
  OUT=$(bash "$SCAN" --path "$1" --no-tools --json 2>/dev/null); RC=$?
}
findings_count() { echo "$OUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('findings_count',-1))" 2>/dev/null || echo -1; }
has_rule() { echo "$OUT" | python3 -c "import sys,json; d=json.load(sys.stdin); print('yes' if any(f.get('rule')=='$1' for f in d.get('findings',[])) else 'no')" 2>/dev/null || echo "?"; }

# 1. Vars públicas por diseño NO bloquean
echo -e "🔍 [1/4] NEXT_PUBLIC_*/VITE_* no se marcan como secreto..."
D1="$TMP_DIR/public"; mkdir -p "$D1"
printf '%s\n' 'const k = process.env.NEXT_PUBLIC_API_KEY;' 'const t = process.env.VITE_PUBLIC_TOKEN;' 'NEXT_PUBLIC_CHATWOOT_WEBSITE_TOKEN=abc' 'VITE_SOME_API_KEY=xyz' > "$D1/app.js"
run_scan "$D1"
if [ "$RC" -eq 0 ] && [ "$(findings_count)" = "0" ]; then
  log_pass "NEXT_PUBLIC_*/VITE_* => 0 bloqueantes (exit=0, findings=0)"
else
  log_fail "NEXT_PUBLIC_*/VITE_* => exit=$RC findings=$(findings_count) (esperado 0/0) OUT=$OUT"
fi

# 2. Secreto real hardcodeado SÍ bloquea
echo -e "🔍 [2/4] Secreto real hardcodeado bloquea..."
D2="$TMP_DIR/secret"; mkdir -p "$D2"
printf '%s\n' "SECRET = 'fixture-value-not-real'" > "$D2/app.js"
run_scan "$D2"
if [ "$RC" -ne 0 ] && [ "$(has_rule EXPOSED_SECRET_CLIENT)" = "yes" ]; then
  log_pass "SECRET hardcodeado => exit!=0 y EXPOSED_SECRET_CLIENT"
else
  log_fail "SECRET hardcodeado => exit=$RC rule_EXPOSED_SECRET_CLIENT=$(has_rule EXPOSED_SECRET_CLIENT) OUT=$OUT"
fi

# 3. Asset compilado excluido
echo -e "🔍 [3/4] Asset compilado (.min.js, /built/) excluido..."
D3="$TMP_DIR/builtapp"; mkdir -p "$D3/built"
printf '%s\n' "element.innerHTML = userInput;" "SECRET = 'fixture-value-not-real'" > "$D3/app.min.js"
printf '%s\n' "element.innerHTML = userInput;" > "$D3/built/app.js"
run_scan "$D3"
if [ "$RC" -eq 0 ] && [ "$(findings_count)" = "0" ]; then
  log_pass "assets compilados => 0 hallazgos (exit=0)"
else
  log_fail "assets compilados => exit=$RC findings=$(findings_count) (esperado 0) OUT=$OUT"
fi

# 4. innerHTML sin justificar SIGUE bloqueando
echo -e "🔍 [4/4] innerHTML/XSS sin justificar bloquea..."
D4="$TMP_DIR/xss"; mkdir -p "$D4"
printf '%s\n' 'el.innerHTML = userInput;' > "$D4/app.js"
run_scan "$D4"
if [ "$RC" -ne 0 ] && [ "$(has_rule XSS_INNER_HTML)" = "yes" ]; then
  log_pass "innerHTML => exit!=0 y XSS_INNER_HTML"
else
  log_fail "innerHTML => exit=$RC rule_XSS_INNER_HTML=$(has_rule XSS_INNER_HTML) OUT=$OUT"
fi

# 5. T-291: sufijo sensible con prefijo público bloquea y el snippet va redactado
echo -e "🔍 [5/7] NEXT_PUBLIC_*SERVICE_ROLE_KEY bloquea, snippet redactado..."
D5="$TMP_DIR/fuga"; mkdir -p "$D5"
printf '%s\n' 'const k = process.env.NEXT_PUBLIC_SUPABASE_SERVICE_ROLE_KEY;' > "$D5/app.js"
printf '%s\n' 'const s = "SECRET = '"'"'valor-sintetico-no-real-1234567890'"'"'";' >> "$D5/app.js"
run_scan "$D5"
if [ "$RC" -ne 0 ] && [ "$(has_rule EXPOSED_SECRET_PUBLIC_PREFIX)" = "yes" ] && ! echo "$OUT" | grep -q "valor-sintetico"; then
  log_pass "sufijo sensible con prefijo público bloquea y no filtra el valor"
else
  log_fail "fuga pública => exit=$RC OUT=$OUT"
fi

# 6. T-291: ignore sin justificación/caducidad o expirado = fallo
echo -e "🔍 [6/7] ignore inválido o expirado bloquea..."
D6="$TMP_DIR/ignore"; mkdir -p "$D6"
printf '%s\n' 'const url = process.env.NEXT_PUBLIC_API_URL;' > "$D6/app.js"
printf '%s\n' 'tests/ sin formato' > "$D6/.security-scan-ignore"
run_scan "$D6"
if [ "$RC" -ne 0 ] && [ "$(has_rule IGNORE_INVALIDO)" = "yes" ]; then
  log_pass "ignore sin formato bloquea"
else
  log_fail "ignore inválido => exit=$RC OUT=$OUT"
fi
printf '%s\n' 'tests/ # motivo válido (expira: 2020-01-01)' > "$D6/.security-scan-ignore"
run_scan "$D6"
if [ "$RC" -ne 0 ] && [ "$(has_rule IGNORE_INVALIDO)" = "yes" ]; then
  log_pass "ignore expirado bloquea"
else
  log_fail "ignore expirado => exit=$RC OUT=$OUT"
fi

# 7. T-291: fixtures versionados demuestran bloqueo sin fugas
echo -e "🔍 [7/7] fixtures de tests/fixtures/security/..."
run_scan "$ROOT_DIR/tests/fixtures/security"
if [ "$RC" -ne 0 ] && ! echo "$OUT" | grep -q "valor-sintetico"; then
  log_pass "fixtures bloquean sin filtrar el valor"
else
  log_fail "fixtures => exit=$RC OUT=$OUT"
fi

echo ""
echo -e "${BLUE}======================================================${NC}"
if [ "$ERRORS" -eq 0 ]; then
  echo -e "${GREEN}  ✅ SECURITY-SCAN: $TESTS_RUN/$TESTS_RUN PASARON${NC}"
  echo -e "${BLUE}======================================================${NC}"
  exit 0
else
  echo -e "${RED}  ❌ SECURITY-SCAN: $ERRORS ERRORES ($TESTS_RUN tests)${NC}"
  echo -e "${BLUE}======================================================${NC}"
  exit 1
fi
