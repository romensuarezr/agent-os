#!/usr/bin/env bash
# Tests T-273: capa "declared" con stubs (salidas literales, sin red).
# Valida JSON, clasificación, cero secretos, MD y exit codes 20/64.
set -u
REPO_ROOT="${REPO_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
SCRIPT="$REPO_ROOT/scripts/ops/inference-matrix-declared.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FAILED=0
pass() { echo "✅ PASS: $1"; }
fail() { echo "❌ FAIL: $1"; FAILED=$((FAILED+1)); }
check() { if eval "$2"; then pass "$1"; else fail "$1"; fi; }

cat > "$TMP/stub.jsonc" <<'EOF'
{
  // comentario
  "model": "stubprov/ok-model",
  "provider": {
    "stubprov": {
      "options": {"apiKey": "sk-SHOULD-NEVER-APPEAR-273", "baseURL": "http://127.0.0.1:9/v1"},
      "models": {
        "ok-model": {"name": "Modelo OK"},
        "limited-429-model": {"name": "Modelo 429"},
        "busy-cooldown-model": {"name": "Modelo cooldown"},
        "no-tool-model": {"name": "Sin tool"},
        "broken-error-model": {"name": "Modelo error"}
      }
    }
  }
}
EOF

# 1) --check contrato
bash "$SCRIPT" --check --config "$TMP/stub.jsonc" --limit 2 > "$TMP/check.json" 2>&1; rc=$?
check "--check exit 0" "[ $rc -eq 0 ]"
check "--check JSON válido y apply_allowed=false" \
  "python3 -c \"import json; d=json.load(open('$TMP/check.json')); assert d['apply_allowed'] is False and d['stateful'] is False and d['declared_count']==2 and d['current_model']=='stubprov/ok-model'\""
check "--check no muestra la clave" "! grep -q 'sk-SHOULD-NEVER-APPEAR' '$TMP/check.json'"

# 2) --declared solo IDs/nombres
bash "$SCRIPT" --declared --config "$TMP/stub.jsonc" > "$TMP/declared.json" 2>&1; rc=$?
check "--declared exit 0" "[ $rc -eq 0 ]"
check "--declared lista 5 modelos sin secretos" \
  "python3 -c \"import json; d=json.load(open('$TMP/declared.json')); ids=[m['id'] for p in d['providers'] for m in p['models']]; assert len(ids)==5 and 'ok-model' in ids\" && ! grep -q sk-SHOULD-NEVER-APPEAR '$TMP/declared.json'"

# 3) --probe clasifica las 5 clases literales
bash "$SCRIPT" --probe --config "$TMP/stub.jsonc" --pause 0 > "$TMP/probe.json" 2>&1; rc=$?
check "--probe exit 0" "[ $rc -eq 0 ]"
check "--probe clasifica ok/429/cooldown/no-tool-call/error" \
  "python3 -c \"
import json
d=json.load(open('$TMP/probe.json'))
cls={r['model']: r['classification'] for r in d['results']}
assert cls=={'ok-model':'ok','limited-429-model':'429','busy-cooldown-model':'cooldown','no-tool-model':'no-tool-call','broken-error-model':'error'}, cls
assert d['probe_count']==5 and all(len(r['probe_tools'])==3 for r in d['results'])
assert all(r['stub'] is True for r in d['results'])
\""
check "--probe no muestra la clave" "! grep -q 'sk-SHOULD-NEVER-APPEAR' '$TMP/probe.json'"

# 4) --report Markdown
bash "$SCRIPT" --report --config "$TMP/stub.jsonc" --pause 0 \
  --md-out "$TMP/report.md" > "$TMP/report.json" 2>"$TMP/report.err"; rc=$?
check "--report exit 0" "[ $rc -eq 0 ]"
check "--report MD con tabla y sin secretos" \
  "grep -q 'Clasificación' '$TMP/report.md' && grep -q 'no-tool-call' '$TMP/report.md' && ! grep -q 'sk-SHOULD' '$TMP/report.md' '$TMP/report.json'"
check "--report JSON válido" "python3 -m json.tool '$TMP/report.json' >/dev/null"

# 5) Precondición bloqueante -> 20
bash "$SCRIPT" --check --config "$TMP/nope.jsonc" > "$TMP/miss.json" 2>&1; rc=$?
check "config ausente exit 20" "[ $rc -eq 20 ]"
check "config ausente JSON con error" "grep -q 'no existe' '$TMP/miss.json'"

# 6) Uso inválido -> 64
bash "$SCRIPT" --nope >"$TMP/bad.out" 2>&1; rc=$?
check "arg desconocido exit 64" "[ $rc -eq 64 ]"

# 7) Test sin red por defecto: lectura de la config DECLARADA por defecto
# (OPENCODE_CONFIG) sin tocar la máquina. Antes dependía de que existiera
# ~/.config/opencode/opencode.jsonc en el HOME del runner (roja en CI).
cp "$TMP/stub.jsonc" "$TMP/declared-default.jsonc"
OPENCODE_CONFIG="$TMP/declared-default.jsonc" bash "$SCRIPT" --declared > "$TMP/real.json" 2>&1; rc=$?
check "--declared real exit 0 (solo lectura)" "[ $rc -eq 0 ]"
check "--declared real no filtra apiKey" "! grep -qi 'apiKey' '$TMP/real.json'"
# 7b) Sin config declarada legible -> exit 20 (fail-closed, sin red)
OPENCODE_CONFIG="$TMP/no-existe.jsonc" bash "$SCRIPT" --declared > "$TMP/miss2.json" 2>&1; rc=$?
check "--declared sin config exit 20" "[ $rc -eq 20 ]"

if [ "$FAILED" -eq 0 ]; then echo "✅ Todos los tests T-273 pasaron."; exit 0;
else echo "❌ $FAILED tests T-273 fallaron."; exit 1; fi
