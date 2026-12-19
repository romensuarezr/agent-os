#!/usr/bin/env bash
# ==============================================================================
# tests/test-verify-goal.sh — Suite determinista para verify-goal.sh y --strict
# ==============================================================================
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VG="$ROOT/scripts/agent/verify-goal.sh"
SEC="$ROOT/scripts/agent/security-scan.sh"
MC="$ROOT/scripts/agent/merge-conditional.sh"
PASS_COUNT=0
FAIL_COUNT=0

note() { echo "  [NOTE] $*"; }
fail() { echo "  [FAIL] $*"; FAIL_COUNT=$((FAIL_COUNT + 1)); }
pass() { echo "  [PASS] $*"; PASS_COUNT=$((PASS_COUNT + 1)); }

mk_repo() {
  local r
  r=$(mktemp -d)
  git -C "$r" init -q -b main
  git -C "$r" config user.email t@t.t; git -C "$r" config user.name t
  mkdir -p "$r/.agents/tasks" "$r/tests" "$r/scripts/agent"
  printf '#!/bin/bash\nexit 0\n' > "$r/tests/validate-control-plane.sh"
  chmod +x "$r/tests/validate-control-plane.sh"
  cp "$VG" "$r/scripts/agent/verify-goal.sh"; chmod +x "$r/scripts/agent/verify-goal.sh"
  if [ -f "$MC" ]; then
    cp "$MC" "$r/scripts/agent/merge-conditional.sh"; chmod +x "$r/scripts/agent/merge-conditional.sh"
  fi
  if [ -f "$SEC" ]; then
    cp "$SEC" "$r/scripts/agent/security-scan.sh"; chmod +x "$r/scripts/agent/security-scan.sh"
  else
    printf '#!/bin/bash\nexit 0\n' > "$r/scripts/agent/security-scan.sh"
    chmod +x "$r/scripts/agent/security-scan.sh"
  fi
  printf '%s' "$r"
}

write_task() {
  local r="$1"
  cat > "$r/.agents/tasks/task-950.md" <<'EOF'
# Task-950 fixture

## Caja de archivos
- `allowed.txt`
- `tests/test-dummy.sh`
- `scripts/agent/security-scan.sh`
EOF
}

# Task con caja ampliada para fixtures de merge-conditional (T6-T12):
# incluye el propio task file, el juez, el merge-conditional y un test.
write_task_expanded() {
  local r="$1"
  cat > "$r/.agents/tasks/task-950.md" <<'EOF'
# Task-950 fixture

## Caja de archivos
- `allowed.txt`
- `tests/test-dummy.sh`
- `scripts/agent/security-scan.sh`
- `scripts/agent/verify-goal.sh`
- `scripts/agent/merge-conditional.sh`
- `.agents/tasks/task-950.md`

## Criterios de done

- [ ] criterio uno
EOF
}

# Task con caja plana (sin backticks) para materialize-sprint.sh
write_task_flat() {
  local r="$1"
  cat > "$r/.agents/tasks/task-950.md" <<'EOF'
# Task-950 fixture

## Caja de archivos
- allowed.txt
- tests/test-dummy.sh
- scripts/agent/security-scan.sh
EOF
}

# Extrae el status de una condición del JSON de merge-conditional.
get_cond() {
  printf '%s' "$1" | python3 -c 'import json,sys
try:
    d=json.load(sys.stdin)
    print(next((c.get("status","") for c in d.get("conditions",[]) if c.get("name")==sys.argv[1]), ""))
except Exception:
    print("")' "$2" 2>/dev/null || echo ""
}

commit_all() {
  local r="$1"
  local msg="$2"
  git -C "$r" add -A
  git -C "$r" commit -qm "$msg"
}

echo "=== T1: --strict con diff vacío => FAIL (exit != 0) ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --json 2>/dev/null)
RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ] && [ "$ST" = "FAIL" ]; then
  pass "T1 exit=$RC status=$ST"
else
  fail "T1 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T2: --strict con --skip-tests => FAIL ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --skip-tests --json 2>/dev/null)
RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ]; then
  pass "T2 exit=$RC status=$ST"
else
  fail "T2 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T3: --strict sin security-scan.sh en el repo fixture => FAIL ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
rm -f "$R/scripts/agent/security-scan.sh"
echo change >> "$R/allowed.txt"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --json 2>/dev/null)
RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ]; then
  pass "T3 exit=$RC status=$ST"
else
  fail "T3 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T4: --strict con diff no vacío, allowlist correcta, runner OK y security-scan OK => PASS ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
mkdir -p "$R/tests"
echo "exit 0" > "$R/tests/test-dummy.sh"
commit_all "$R" "change allowed"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --json 2>/dev/null)
RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -eq 0 ] && [ "$ST" = "PASS" ]; then
  pass "T4 exit=$RC status=$ST"
else
  fail "T4 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T5 (regresion): sin --strict, --skip-tests no aborta ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --skip-tests --json 2>/dev/null)
RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -eq 0 ] && [ "$ST" = "PASS" ]; then
  pass "T5 exit=$RC status=$ST"
else
  fail "T5 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T6: merge-conditional ignora verify-goal manipulado en el árbol y usa el de la BASE ==="
R=$(mk_repo)
write_task_expanded "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-dummy.sh"
cat > "$R/scripts/agent/verify-goal.sh" <<'EOF'
#!/bin/bash
echo '{"task_id":"T-950","status":"FAIL","allowlist_pass":false,"tests_pass":false,"security_pass":false,"violations":["manipulado"],"exit_code":1}'
exit 1
EOF
chmod +x "$R/scripts/agent/verify-goal.sh"
commit_all "$R" "manipular juez en el arbol"
OUT=$(cd "$R" && bash scripts/agent/merge-conditional.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
JST=$(get_cond "$OUT" judge)
if [ "$JST" = "PASS" ]; then
  pass "T6 judge=$JST (rc=$RC global, CI ausente) con verify-goal manipulado en el arbol"
else
  fail "T6 judge=$JST out=$OUT"
fi
rm -rf "$R"

echo "=== T7: juez de la BASE con exit 1 y JSON PASS => condicion judge FAIL ==="
R=$(mk_repo)
write_task_expanded "$R"
cat > "$R/scripts/agent/verify-goal.sh" <<'EOF'
#!/bin/bash
echo '{"task_id":"T-950","status":"PASS","allowlist_pass":true,"tests_pass":true,"security_pass":true,"violations":[],"exit_code":1}'
exit 1
EOF
chmod +x "$R/scripts/agent/verify-goal.sh"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-dummy.sh"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/merge-conditional.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
JST=$(get_cond "$OUT" judge)
if [ "$JST" = "FAIL" ]; then
  pass "T7 judge=$JST (exit 1 pese a JSON PASS no pasa)"
else
  fail "T7 judge=$JST out=$OUT"
fi
rm -rf "$R"

echo "=== T8: juez de la BASE con exit 0 y JSON invalido => condicion judge FAIL ==="
R=$(mk_repo)
write_task_expanded "$R"
cat > "$R/scripts/agent/verify-goal.sh" <<'EOF'
#!/bin/bash
echo 'esto-no-es-json'
exit 0
EOF
chmod +x "$R/scripts/agent/verify-goal.sh"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-dummy.sh"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/merge-conditional.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
JST=$(get_cond "$OUT" judge)
if [ "$JST" = "FAIL" ]; then
  pass "T8 judge=$JST (exit 0 con JSON invalido no pasa)"
else
  fail "T8 judge=$JST out=$OUT"
fi
rm -rf "$R"

echo "=== T9: security-scan de la BASE con exit 1 y JSON PASS => secrets FAIL ==="
R=$(mk_repo)
write_task_expanded "$R"
cat > "$R/scripts/agent/security-scan.sh" <<'EOF'
#!/bin/bash
echo '{"status":"PASS"}'
exit 1
EOF
chmod +x "$R/scripts/agent/security-scan.sh"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-dummy.sh"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/merge-conditional.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
SST=$(get_cond "$OUT" secrets)
if [ "$SST" = "FAIL" ]; then
  pass "T9 secrets=$SST (exit 1 pese a JSON PASS no pasa)"
else
  fail "T9 secrets=$SST out=$OUT"
fi
rm -rf "$R"

echo "=== T10: security-scan de la BASE con exit 0 y JSON invalido => secrets FAIL ==="
R=$(mk_repo)
write_task_expanded "$R"
cat > "$R/scripts/agent/security-scan.sh" <<'EOF'
#!/bin/bash
echo 'esto-no-es-json'
exit 0
EOF
chmod +x "$R/scripts/agent/security-scan.sh"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-dummy.sh"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/merge-conditional.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
SST=$(get_cond "$OUT" secrets)
if [ "$SST" = "FAIL" ]; then
  pass "T10 secrets=$SST (exit 0 con JSON invalido no pasa)"
else
  fail "T10 secrets=$SST out=$OUT"
fi
rm -rf "$R"

echo "=== T12: --strict, task en caja pero edicion no-checkbox => FAIL ==="
R=$(mk_repo)
write_task_expanded "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo "texto libre no checkbox" >> "$R/.agents/tasks/task-950.md"
echo change >> "$R/allowed.txt"
commit_all "$R" "editar task libremente"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ] && [ "$ST" = "FAIL" ]; then
  pass "T12 exit=$RC status=$ST"
else
  fail "T12 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T13: merge-conditional usa el verify-goal de la BASE aunque el del arbol diga PASS ==="
R=$(mk_repo)
write_task_expanded "$R"
cat > "$R/scripts/agent/verify-goal.sh" <<'EOF'
#!/bin/bash
echo '{"task_id":"T-950","status":"FAIL","allowlist_pass":false,"tests_pass":false,"security_pass":false,"violations":["base-falla"],"exit_code":1}'
exit 1
EOF
chmod +x "$R/scripts/agent/verify-goal.sh"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-dummy.sh"
cat > "$R/scripts/agent/verify-goal.sh" <<'EOF'
#!/bin/bash
echo '{"task_id":"T-950","status":"PASS","allowlist_pass":true,"tests_pass":true,"security_pass":true,"violations":[],"exit_code":0}'
exit 0
EOF
chmod +x "$R/scripts/agent/verify-goal.sh"
commit_all "$R" "manipular juez a PASS en el arbol"
OUT=$(cd "$R" && bash scripts/agent/merge-conditional.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
JST=$(get_cond "$OUT" judge)
if [ "$JST" = "FAIL" ]; then
  pass "T13 judge=$JST (PASS del arbol ignorado; manda el FAIL de la BASE)"
else
  fail "T13 judge=$JST out=$OUT"
fi
rm -rf "$R"

echo "=== T15: --strict con --skip-security => FAIL ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
commit_all "$R" "change"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --skip-security --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ] && [ "$ST" = "FAIL" ]; then
  pass "T15 exit=$RC status=$ST"
else
  fail "T15 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T16: --strict con --fast y --allow-dirty (working tree sucio permitido) => PASS ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
commit_all "$R" "change"
echo dirty >> "$R/allowed.txt"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --fast --allow-dirty --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -eq 0 ] && [ "$ST" = "PASS" ]; then
  pass "T16 exit=$RC status=$ST"
else
  fail "T16 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T17: --strict con security-scan presente pero en fallo (exit 1) => FAIL ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
cat > "$R/scripts/agent/security-scan.sh" <<'EOF'
#!/bin/bash
echo '{"status":"FAIL"}'
exit 1
EOF
chmod +x "$R/scripts/agent/security-scan.sh"
echo change >> "$R/allowed.txt"
commit_all "$R" "security-scan en fallo"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ] && [ "$ST" = "FAIL" ]; then
  pass "T17 exit=$RC status=$ST"
else
  fail "T17 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T20: merge-conditional usa el security-scan de la BASE aunque el del arbol diga FAIL ==="
R=$(mk_repo)
write_task_expanded "$R"
cat > "$R/scripts/agent/security-scan.sh" <<'EOF'
#!/bin/bash
echo '{"status":"PASS"}'
exit 0
EOF
chmod +x "$R/scripts/agent/security-scan.sh"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
echo change >> "$R/allowed.txt"
printf '#!/bin/bash\nexit 0\n' > "$R/tests/test-dummy.sh"
cat > "$R/scripts/agent/security-scan.sh" <<'EOF'
#!/bin/bash
echo '{"status":"FAIL"}'
exit 1
EOF
chmod +x "$R/scripts/agent/security-scan.sh"
commit_all "$R" "manipular security-scan a FAIL en el arbol"
OUT=$(cd "$R" && bash scripts/agent/merge-conditional.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
SST=$(get_cond "$OUT" secrets)
if [ "$SST" = "PASS" ]; then
  pass "T20 secrets=$SST (FAIL del arbol ignorado; manda el PASS de la BASE)"
else
  fail "T20 secrets=$SST out=$OUT"
fi
rm -rf "$R"

echo "=== T21 (regresion): SIN --strict, security-scan ausente no aborta (comportamiento previo) ==="
R=$(mk_repo)
write_task "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
rm -f "$R/scripts/agent/security-scan.sh"
echo change >> "$R/allowed.txt"
commit_all "$R" "sin security-scan sin strict"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -eq 0 ] && [ "$ST" = "PASS" ]; then
  pass "T21 exit=$RC status=$ST"
else
  fail "T21 exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

echo "=== T22 (regresion): solo toggle de checkbox en task propio (en caja de la base) => FAIL con --strict ==="
R=$(mk_repo)
write_task_expanded "$R"
echo base > "$R/allowed.txt"
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
sed -i 's/- \[ \]/- [x]/' "$R/.agents/tasks/task-950.md"
echo change >> "$R/allowed.txt"
commit_all "$R" "solo toggle checkbox"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --strict --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ] && [ "$ST" = "FAIL" ] && grep -q 'Diff toca el task file de la propia tarea' <<< "$OUT"; then
  pass "T22 exit=$RC status=$ST"
else
  fail "T22 exit=$RC status=$ST out=$OUT"
fi
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -ne 0 ] && [ "$ST" = "FAIL" ] && grep -q 'Diff toca el task file de la propia tarea' <<< "$OUT"; then
  pass "T22-sin-strict exit=$RC status=$ST"
else
  fail "T22-sin-strict exit=$RC status=$ST out=$OUT"
fi
rm -rf "$R"

# T23 (flat: no backticks in box, materialize-sprint.sh style)
R=$(mk_repo)
printf '#!/bin/bash\nexit 0\n' > "$R/tests/validate-control-plane.sh" 2>/dev/null || true
cat > "$R/.agents/tasks/task-950.md" <<'EOF'
# Task-950 fixture

## Caja de archivos
- allowed.txt
- tests/test-dummy.sh
- scripts/agent/security-scan.sh
EOF
commit_all "$R" "base"
git -C "$R" checkout -q -b feat/T-950-coder
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-950 --base main --json 2>/dev/null); RC=$?
ST=$(python3 -c "import json,sys; print(json.load(sys.stdin).get('status',''))" <<< "$OUT" 2>/dev/null || echo "")
if [ $RC -eq 0 ] && [ "$ST" = "PASS" ]; then
  pass "T23 flat-format (no backticks) accepted as PASS"
else
  fail "T23 flat-format rejected RC=$RC ST=$ST out=$OUT"
fi
rm -rf "$R"

echo "======================================================"
echo "  RESULTADO FINAL DE TESTS:"
echo "  PASS = $PASS_COUNT"
echo "  FAIL = $FAIL_COUNT"
echo "======================================================"
if [ "$FAIL_COUNT" -eq 0 ]; then
  exit 0
else
  exit 1
fi
