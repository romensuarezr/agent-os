#!/usr/bin/env bash
# test-dispatch-concurrency.sh — T-298 criterio 12: límite de concurrencia =
# parada y escalada al operador, sin caída a subagente nativo.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
export WORKTREE_MIN_FREE_GB=0
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"; mkdir -p "$R"
git -C "$R" init -q -b main
git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
echo base > "$R/file.txt"; git -C "$R" add -A; git -C "$R" commit -qm base
# Dos carriles activos ocupan el límite C=2
git -C "$R" worktree add -q "$TMP/repo-T-901" -b feat/T-901-coder
git -C "$R" worktree add -q "$TMP/repo-T-902" -b feat/T-902-coder
# Tercer despacho: rechazo con escalada, exit 29, sin crear worktree
OUT="$(cd "$R" && bash "$ROOT/scripts/agent/worktree-dispatch.sh" --task-id T-903 --json 2>&1)"; RC=$?
[ "$RC" -eq 29 ] || { echo "FAIL rc=$RC esperado 29: $OUT"; exit 1; }
echo "$OUT" | grep -q 'CONCURRENCY_LIMIT_REACHED' || { echo "FAIL sin estado: $OUT"; exit 1; }
echo "$OUT" | grep -q 'escalada al operador' || { echo "FAIL sin escalada: $OUT"; exit 1; }
echo "$OUT" | grep -q 'sin subagente nativo' || { echo "FAIL sin prohibición nativa: $OUT"; exit 1; }
[ ! -e "$TMP/repo-T-903" ] || { echo "FAIL creó worktree pese al límite"; exit 1; }
echo "PASS worktree-dispatch para y escala ante concurrencia"
# opencode-dispatch propaga el estado, no lo disfraza de WORKTREE_ERROR.
# Fixture: copia mínima del repo real para que REPO_ROOT sea el fixture.
F="$TMP/fixture"; mkdir -p "$F/scripts/agent" "$F/.agents/config"
cp "$ROOT/scripts/agent/opencode-dispatch.sh" "$F/scripts/agent/"
cp "$ROOT/scripts/agent/worktree-dispatch.sh" "$F/scripts/agent/"
cp -r "$ROOT/scripts/agent/lib" "$F/scripts/agent/lib" 2>/dev/null || true
git -C "$F" init -q -b main; git -C "$F" config user.email t@t.t; git -C "$F" config user.name t
echo base > "$F/file.txt"; git -C "$F" add -A; git -C "$F" commit -qm base
git -C "$F" worktree add -q "$TMP/fixture-T-901" -b feat/T-901-coder
git -C "$F" worktree add -q "$TMP/fixture-T-902" -b feat/T-902-coder
NOW="$(date -u +%Y-%m-%dT%H:%M:%S)"
cat > "$F/.agents/config/model-inventory.yaml" <<EOF
generated_at: '$NOW'
providers:
  freellmapi:
    models:
    - id: gemma-4-31b
      probe: {status: tool_ok, date: '$NOW'}
EOF
echo "excluded: []" > "$F/.agents/config/model-denylist.yaml"
git -C "$F" add -A; git -C "$F" commit -qm inventario
OUT="$(cd "$F" && AGENT_OS_TEST_MODE=1 bash scripts/agent/opencode-dispatch.sh --task-id T-903 --model freellmapi/gemma-4-31b --instruction "fixture" --json 2>&1)"; RC=$?
if [ "$RC" -eq 29 ] && echo "$OUT" | grep -q 'CONCURRENCY_LIMIT_REACHED'; then
  echo "PASS opencode-dispatch propaga CONCURRENCY_LIMIT_REACHED"
else
  echo "FAIL opencode rc=$RC: $OUT"; exit 1
fi
echo "OK test-dispatch-concurrency"
# sprint-step propaga concurrencia en su JSON de una línea (camino del coordinador)
S="$TMP/step"; mkdir -p "$S/scripts/agent" "$S/tests"
cp "$ROOT/scripts/agent/sprint-step.sh" "$S/scripts/agent/"
cat > "$S/tests/stub-worktree.sh" <<'EOF'
#!/usr/bin/env bash
echo '{"status":"CONCURRENCY_LIMIT_REACHED","exit_code":29}'
exit 29
EOF
git -C "$S" init -q -b main; git -C "$S" config user.email t@t.t; git -C "$S" config user.name t
git -C "$S" add -A; git -C "$S" commit -qm base
OUT="$(cd "$S" && AGENT_OS_TEST_MODE=1 SPRINT_STEP_WORKTREE_BIN="$S/tests/stub-worktree.sh" \
  bash scripts/agent/sprint-step.sh dispatch T-903 --instruction fixture --model freellmapi/gemma-4-31b 2>&1)"; RC=$?
[ "$RC" -eq 29 ] || { echo "FAIL sprint-step rc=$RC: $OUT"; exit 1; }
echo "$OUT" | grep -q '"code":"CONCURRENCY_LIMIT_REACHED"' || { echo "FAIL sprint-step sin código: $OUT"; exit 1; }
echo "$OUT" | grep -q 'escalada al operador' || { echo "FAIL sprint-step sin escalada: $OUT"; exit 1; }
echo "$OUT" | grep -q 'sin subagente nativo' || { echo "FAIL sprint-step sin prohibición: $OUT"; exit 1; }
echo "PASS sprint-step propaga concurrencia con escalada"
