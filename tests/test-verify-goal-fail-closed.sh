#!/usr/bin/env bash
# tests/test-verify-goal-fail-closed.sh — T-280: juez fail-closed.
# Cubre: caja ampliada en WT -> FAIL; task en diff -> FAIL; sin allowlist -> FAIL
# con/sin --strict; sin runner/base -> FAIL; VERIFY_GOAL_BIN fuera de tests ignorado;
# opencode-dispatch.sh invoca con --strict. Sin red; repos temporales mktemp.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VG="$ROOT/scripts/agent/verify-goal.sh"
DISPATCH="$ROOT/scripts/agent/opencode-dispatch.sh"
FAILURES=0
note() { echo "  $*"; }
fail() { echo "  FAIL: $*"; FAILURES=$((FAILURES+1)); }
mk_repo() {
  R=$(mktemp -d)
  git -C "$R" init -q -b main
  git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
  mkdir -p "$R/.agents/tasks" "$R/tests"
  printf '#!/bin/bash\nexit 0\n' > "$R/tests/validate-control-plane.sh"; chmod +x "$R/tests/validate-control-plane.sh"
  mkdir -p "$R/scripts/agent"
  cp "$VG" "$R/scripts/agent/verify-goal.sh"; chmod +x "$R/scripts/agent/verify-goal.sh"
}
write_task() {
  cat > "$R/.agents/tasks/task-900.md" <<'EOF'
# Task-900 fixture

## Caja de archivos
- `allowed.txt`
EOF
}
commit_all() { git -C "$R" add -A; git -C "$R" commit -qm "$1"; }

echo "== T1: caja ampliada en working tree -> FAIL (allowlist desde la base) =="
mk_repo; write_task; echo base > "$R/allowed.txt"; echo x > "$R/other.txt"; commit_all base
git -C "$R" checkout -q -b feat/T-900-coder
cat > "$R/.agents/tasks/task-900.md" <<'EOF'
# Task-900 fixture

## Caja de archivos
- `allowed.txt`
- `other.txt`
EOF
echo change >> "$R/other.txt"; commit_all ampliar
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-900 --base main --skip-security --json 2>/dev/null); RC=$?
echo "$OUT"
[ $RC -ne 0 ] && echo "$OUT" | grep -q '"status": "FAIL"' && echo "$OUT" | grep -q 'other.txt' && note "T1 OK rc=$RC" || fail "T1 rc=$RC out=$OUT"
rm -rf "$R"

echo "== T2: diff toca el task file -> FAIL =="
mk_repo; write_task; echo base > "$R/allowed.txt"; commit_all base
git -C "$R" checkout -q -b feat/T-900-coder
echo edit >> "$R/.agents/tasks/task-900.md"; echo change >> "$R/allowed.txt"; commit_all tocar-task
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-900 --base main --skip-security --json 2>/dev/null); RC=$?
echo "$OUT"
[ $RC -ne 0 ] && echo "$OUT" | grep -q '"status": "FAIL"' && echo "$OUT" | grep -q 'task-900.md' && note "T2 OK rc=$RC" || fail "T2 rc=$RC out=$OUT"
rm -rf "$R"

echo "== T3: sin allowlist -> FAIL con y sin --strict =="
mk_repo; echo base > "$R/f.txt"; commit_all base
git -C "$R" checkout -q -b feat/T-901-coder; echo change >> "$R/f.txt"; commit_all cambio
for MODE in "" "--strict"; do
  OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-901 --base main --skip-security $MODE --json 2>/dev/null); RC=$?
  echo "mode='$MODE' rc=$RC out=$OUT"
  [ $RC -ne 0 ] && echo "$OUT" | grep -q '"status": "FAIL"' && note "T3 OK mode='$MODE'" || fail "T3 mode='$MODE' rc=$RC"
done
rm -rf "$R"

echo "== T4: sin runner detectable -> FAIL =="
mk_repo; write_task; echo base > "$R/allowed.txt"; commit_all base
git -C "$R" checkout -q -b feat/T-900-coder; echo change >> "$R/allowed.txt"; commit_all cambio
rm -f "$R/tests/validate-control-plane.sh"; rmdir "$R/tests" 2>/dev/null || true
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-900 --base main --skip-security --json 2>/dev/null); RC=$?
echo "$OUT"
[ $RC -ne 0 ] && echo "$OUT" | grep -q '"status": "FAIL"' && echo "$OUT" | grep -q 'runner' && note "T4 OK rc=$RC" || fail "T4 rc=$RC out=$OUT"
rm -rf "$R"

echo "== T5: base no resoluble -> FAIL =="
mk_repo; write_task; echo base > "$R/allowed.txt"; commit_all base
git -C "$R" checkout -q -b feat/T-900-coder; echo change >> "$R/allowed.txt"; commit_all cambio
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-900 --base rama-inexistente-xyz --skip-security --json 2>/dev/null); RC=$?
echo "$OUT"
[ $RC -ne 0 ] && echo "$OUT" | grep -q '"status": "FAIL"' && note "T5 OK rc=$RC" || fail "T5 rc=$RC out=$OUT"
rm -rf "$R"

echo "== T6: VERIFY_GOAL_BIN=/bin/true fuera de tests -> ignorado =="
# Inspeccion determinista del dispatcher: la guardia resuelve al script del repo
# y el juez se invoca con --strict. Ejecutar el dispatcher completo exige modelo
# valido; la guarda se ejerce aqui extrayendo la funcion del propio script.
GUARD_OUT=$(AGENT_OS_TEST_MODE= bash -c '
  src="'"$DISPATCH"'"
  eval "$(sed -n "/^resolve_guarded_bin()/,/^}/p" "$src")"
  REPO_ROOT="'"$ROOT"'"
  resolve_guarded_bin "/bin/true" "$REPO_ROOT/scripts/agent/verify-goal.sh" 2>/tmp/guard-$$.log
  cat /tmp/guard-$$.log
')
echo "guard_out=[${GUARD_OUT}]"
echo "$GUARD_OUT" | grep -q "scripts/agent/verify-goal.sh" && echo "$GUARD_OUT" | grep -q "\[guard\]" && note "T6 OK binario ignorado" || fail "T6 guard_out=$GUARD_OUT"
grep -q -- '--strict' "$DISPATCH" && grep -q 'VERIFY_GOAL_BIN_USED' "$DISPATCH" && note "T6b OK dispatcher usa --strict + guarda" || fail "T6b dispatcher sin --strict/guarda"

echo "== T7: dispatcher invoca al juez con --strict (dry/inspeccion) =="
if grep -q -- '"--strict"' "$DISPATCH"; then note "T7 OK --strict en VERIFY_GOAL_ARGS"; else fail "T7 sin --strict en args"; fi
if bash -n "$DISPATCH" 2>/dev/null; then note "T7b OK sintaxis dispatcher"; else fail "T7b sintaxis"; fi

echo "== T8: repo master de 1 commit, sin main/origin (regresion CI Test 13a) =="
# Reproduce el entorno CI: rama por defecto master, un solo commit, sin main
# ni origin/main. La resolucion de base no debe aceptar la salida parcial de
# `git rev-parse HEAD~1` (imprime "HEAD~1" por stdout y falla) -> BASE_REF
# multilinea invalida. Debe resolver a HEAD y dar PASS estilo Test 13a.
R=$(mktemp -d)
git -C "$R" init -q -b master
git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
mkdir -p "$R/.agents/tasks" "$R/scripts/agent"
cat > "$R/.agents/tasks/task-185.md" <<'EOF'
# Task-185 fixture

## Caja de archivos
- `foo.txt`
EOF
echo original > "$R/foo.txt"
cp "$VG" "$R/scripts/agent/verify-goal.sh"; chmod +x "$R/scripts/agent/verify-goal.sh"
commit_all "initial master"
echo modified >> "$R/foo.txt"
OUT=$(cd "$R" && bash scripts/agent/verify-goal.sh --task-id T-185 --skip-security --allow-dirty --test-cmd "true && true" --json 2>/tmp/t8-$$.log); RC=$?
echo "$OUT"; grep "Base ref:" /tmp/t8-$$.log || true
BASELINE=$(grep "Base ref:" /tmp/t8-$$.log || true)
if [ $RC -eq 0 ] && echo "$OUT" | grep -q '"status": "PASS"' && ! echo "$BASELINE" | grep -qE 'HEAD~1|^[[:space:]]*$' && echo "$BASELINE" | grep -q 'HEAD'; then
  note "T8 OK rc=$RC base=$BASELINE"
else
  fail "T8 rc=$RC out=$OUT baseline=[$BASELINE]"
fi
rm -rf "$R" /tmp/t8-$$.log

if [ "$FAILURES" -eq 0 ]; then echo "ALL_OK test-verify-goal-fail-closed"; exit 0; else echo "FAILURES=$FAILURES"; exit 1; fi
