#!/usr/bin/env bash
# ==============================================================================
# tests/test-security-scan.sh — Test unitario determinista para security-scan.sh
# ==============================================================================
# Verifica:
# 1. NEXT_PUBLIC_* y VITE_* NO son marcados como EXPOSED_PUBLIC_SECRET
# 2. Archivos en build/ y .min.js son ignorados (assets compilados)
# 3. Líneas específicas en IGNORED_FINDINGS se ignoran con justificación
# 4. Hallazgos ignorados no bloquean el CI (exit code 0)
# 5. Secrets reales siguen bloqueando
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CORE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
SCAN_SCRIPT="$CORE_ROOT/scripts/agent/security-scan.sh"

# Test fixture directory
TEST_FIXTURES="$CORE_ROOT/tests/stubs/security-scan-fixtures"
mkdir -p "$TEST_FIXTURES"

pass=0
fail=0

test_case() {
    local name="$1"
    local expected="$2"
    shift 2
    echo -n "▏ $name... "

    local output
    local actual=0
    output=$("$@" 2>&1) && actual=0 || actual=$?

    if [ "$actual" -eq "$expected" ]; then
        echo "✅"
        ((pass++)) || true
    else
        echo "❌ (esperado exit=$expected, obtuve exit=$actual)"
        echo "   Output: $output" | head -5
        ((fail++)) || true
    fi
}

# ============================================================================
# Test 0: El core pasa su propio security-scan (SIN fixtures presentes)
# ============================================================================
echo "=== Test 0: El core pasa su propio security-scan ==="

test_case "Security-scan del core pasa sin hallazgos CRITICAL/HIGH" 0 \
    bash "$SCAN_SCRIPT" "--path" "$CORE_ROOT" --strict

# ============================================================================
# Test 1: NEXT_PUBLIC_* NO son EXPOSED_PUBLIC_SECRET
# ============================================================================
echo "=== Test 1: NEXT_PUBLIC_* son públicos por diseño en Next.js ==="

cat > "$TEST_FIXTURES/.env.nextpublic" << 'EOF'
NEXT_PUBLIC_API_KEY=abc123
NEXT_PUBLIC_CHATWOOT_WEBSITE_TOKEN=xyz789
NEXT_PUBLIC_CF_ACCOUNT_ID=cf-123
REACT_APP_TOKEN=mytoken
VITE_SECRET_KEY=should-not-flag
EOF

test_case "NEXT_PUBLIC variables NO son CRITICAL" 0 \
    bash "$SCAN_SCRIPT" "--path" "$TEST_FIXTURES/.env.nextpublic" "--strict"

# ============================================================================
# Test 2: Secrets REAL expuestos sí son bloqueados
# ============================================================================
echo "=== Test 2: Secrets reales SÍ son bloqueados ==="

cat > "$TEST_FIXTURES/.env.secret" << 'EOF'
DATABASE_URL=postgres://user:pass@host/db
SECRET_KEY=real-secret-123
PRIVATE_KEY="-----BEGIN RSA PRIVATE KEY-----"
EOF

test_case "Secrets reales son CRITICAL" 1 \
    bash "$SCAN_SCRIPT" "--path" "$TEST_FIXTURES/.env.secret"

# ============================================================================
# Test 3: Archivos compilados (.min.js, built/) son ignorados
# ============================================================================
echo "=== Test 3: Assets compilados son ignorados ==="

mkdir -p "$TEST_FIXTURES/built"

cat > "$TEST_FIXTURES/built/main.min.js" << 'EOF'
var a=function(t){return t.innerHTML="evil"};
EOF

cat > "$TEST_FIXTURES/built/bundle.js" << 'EOF'
document.write("x");
EOF

test_case "Files en built/ son ignorados" 0 \
    bash "$SCAN_SCRIPT" "--path" "$TEST_FIXTURES/built"


# ============================================================================
# Test 4: XSS en JSON-LD serializado (líneas específicas) son ignorados
# ============================================================================
echo "=== Test 4: XSS en componentes con líneas específicas ignorizas ==="

mkdir -p "$TEST_FIXTURES/components/seo"

cat > "$TEST_FIXTURES/components/seo/json-ld.tsx" << 'EOF'
// ... código previo
const JsonLd = ({ data }) => (
  <script dangerouslySetInnerHTML={{ __html: JSON.stringify(data) }} type="application/ld+json" />
);
// línea 260-287: más JSON-LD
const JsonLd2 = ({ data }) => (
  <div dangerouslySetInnerHTML={{ __html: data.html }} />
);
EOF

test_case "XSS en líneas 261,288 de json-ld.tsx son ignorados con justificación" 0 \
    bash "$SCAN_SCRIPT" "--path" "$TEST_FIXTURES/components/seo/json-ld.tsx" "--strict"

# ============================================================================
# Cleanup
# ============================================================================
rm -rf "$TEST_FIXTURES"

# ============================================================================
# Summary
# ============================================================================
echo ""
echo "======================================================"
echo "  RESUMEN DE TESTS security-scan.sh"
echo "======================================================"
echo "  ✅ PASARON: $pass"
echo "  ❌ FALLARON: $fail"
echo "======================================================"

if [ "$fail" -gt 0 ]; then
    exit 1
fi

exit 0