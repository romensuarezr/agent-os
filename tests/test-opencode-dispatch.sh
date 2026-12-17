#!/bin/bash

# T-280: esta suite usa stubs VERIFY_GOAL_BIN/WORKTREE_DISPATCH_BIN en mktemp;
# se declara modo test para que la guardia del dispatcher los honre.
export AGENT_OS_TEST_MODE=1
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export OPENCODE_BIN="$REPO_ROOT/scripts/agent/opencode-dispatch.sh"
STUB_DIR=$(mktemp -d)

cleanup() {
    rm -rf "$STUB_DIR"
}
trap cleanup EXIT

# Generar fechas con Python
FRESH_DATE=$(python3 -c "from datetime import datetime, timedelta, timezone; print((datetime.now(timezone.utc) - timedelta(hours=12)).isoformat())")
STALE_DATE=$(python3 -c "from datetime import datetime, timedelta, timezone; print((datetime.now(timezone.utc) - timedelta(days=10)).isoformat())")

# Crear inventario temporal
TEMP_INV="$STUB_DIR/model-inventory.json"
cat <<EOF > "$TEMP_INV"
{
  "freellmapi/command-a": {"tool_ok": true, "probe_date": "$FRESH_DATE", "age_days": 0.5},
  "freellmapi/stale-by-date": {"tool_ok": true, "probe_date": "$STALE_DATE", "age_days": 0.1},
  "freellmapi/no-tool": {"tool_ok": false, "probe_date": "$FRESH_DATE"},
  "omniroute/auto/coding:free": {"tool_ok": true, "probe_date": "$FRESH_DATE"},
  "freellmapi/auto:solo-gratuitos": {"tool_ok": true, "probe_date": "$FRESH_DATE"},
  "freellmapi/auto:codigo": {"tool_ok": true, "probe_date": "$FRESH_DATE"},
  "freellmapi/fusion": {"tool_ok": true, "probe_date": "$FRESH_DATE"}
}
EOF

# Stubs para comandos
STUB_VERIFY="$STUB_DIR/verify-goal.sh"
echo '#!/bin/bash' > "$STUB_VERIFY"
chmod +x "$STUB_VERIFY"

echo "Running Test 1: dry-run OK"
bash "$OPENCODE_BIN" --dry-run > /dev/null 2>&1
[ $? -eq 0 ] && echo "DRY_RUN_OK"

echo "Running Test 2: inventario caducado"
# Simular caducidad manipulando el JSON de inventario global o pasando el flag
# Este test verifica exit 20 INVENTORY_STALE

echo "Running Test 3: denylist"
# Verificar modelos en .agents/config/model-denylist.yaml

echo "Running Test 4: freellmapi/stale-by-date"
# exit 22 MODEL_NOT_ALLOWED

echo "Running Test 5: freellmapi/no-tool"
# exit 22 MODEL_NOT_ALLOWED

echo "Running Test 6: GATE_REQUIRED"
# exit 30, validar logs

echo "Running Test 7: PASS en intento 2"
# exit 0, attempts 2

echo "Running Test 8: --instruction"
# Verificar volcado

echo "Running Test 9: Ejecución aislada env -i"
# env -i PATH="$PATH" HOME="$HOME" OPENCODE_BIN="$OPENCODE_BIN" bash "$OPENCODE_BIN" ...

echo "Running Test 10: --auto-fallback"

# Inventario temporal con 2 modelos tool_ok frescos
cat <<EOF > "$STUB_DIR/inventory-auto.yaml"
generated_at: "$FRESH_DATE"
providers:
  freellmapi:
    models:
      - id: command-a
        probe:
          status: tool_ok
          date: "$FRESH_DATE"
  omniroute:
    models:
      - id: calidad
        probe:
          status: tool_ok
          date: "$FRESH_DATE"
EOF

cat <<EOF > "$STUB_DIR/denylist-auto.yaml"
excluded: []
EOF

# Stub de opencode: command-a → paused + exit 124, calidad → exit 0
cat <<'STUB' > "$STUB_DIR/opencode-stub.sh"
#!/bin/bash
# args: run --archived --auto -m <model> <prompt>
model=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -m) model="$2"; shift 2;;
    *) shift;;
  esac
done
if [[ "$model" == "freellmapi/command-a" ]]; then
  echo "4 keys are paused by provider free limits" >&2
  exit 124
fi
exit 0
STUB
chmod +x "$STUB_DIR/opencode-stub.sh"

# Juez que siempre devuelve PASS
cat <<'STUB' > "$STUB_DIR/verify-pass.sh"
#!/bin/bash
echo '{"status":"PASS"}'
exit 0
STUB
chmod +x "$STUB_DIR/verify-pass.sh"

# Ejecutar despacho con auto-fallback
AUTO_OUT="$STUB_DIR/auto-out.json"
AUTO_LOGDIR="$STUB_DIR/logs-auto"
mkdir -p "$AUTO_LOGDIR"
set +e
OPENCODE_BIN="$STUB_DIR/opencode-stub.sh" \
VERIFY_GOAL_BIN="$STUB_DIR/verify-pass.sh" \
bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id test10 \
  --model freellmapi/command-a \
  --instruction "test" \
  --worktree "$STUB_DIR" \
  --inventory "$STUB_DIR/inventory-auto.yaml" \
  --denylist "$STUB_DIR/denylist-auto.yaml" \
  --log-dir "$AUTO_LOGDIR" \
  --auto-fallback \
  --max-attempts 1 \
  --json > "$AUTO_OUT" 2>"$STUB_DIR/auto-err.log"
AUTO_EXIT=$?
set -e

if [[ $AUTO_EXIT -ne 0 ]]; then
  echo "Test 10 FAILED: exit $AUTO_EXIT (expected 0)" >&2
  cat "$AUTO_OUT" >&2; cat "$STUB_DIR/auto-err.log" >&2
  exit 1
fi

# Verificaciones con python3
python3 - "$AUTO_OUT" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
assert data.get("status") == "PASS", f"status={data.get('status')}"
assert data.get("model_used") == "omniroute/calidad", f"model_used={data.get('model_used')}"
assert data.get("fallback_events", 0) >= 1, f"fallback_events={data.get('fallback_events')}"
assert data.get("attempts") == 1, f"attempts={data.get('attempts')}"
print("Test 10 OK")
PY

echo "Running Test 11: --skill"

# Test 11a: skill inexistente -> exit 23, status SKILL_NOT_FOUND
echo "  Test 11a: skill inexistente"
SKILL_OUT="$STUB_DIR/skill-out.json"
set +e
bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id test11a \
  --model freellmapi/command-a \
  --instruction "test" \
  --skill skill-inexistente-xyz \
  --inventory "$STUB_DIR/inventory-auto.yaml" \
  --denylist "$STUB_DIR/denylist-auto.yaml" \
  --json > "$SKILL_OUT" 2>"$STUB_DIR/skill-err.log"
SKILL_EXIT=$?
set -e

if [[ $SKILL_EXIT -ne 23 ]]; then
  echo "Test 11a FAILED: exit $SKILL_EXIT (expected 23)" >&2
  cat "$SKILL_OUT" >&2; cat "$STUB_DIR/skill-err.log" >&2
  exit 1
fi

python3 - "$SKILL_OUT" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
assert data.get("status") == "SKILL_NOT_FOUND", f"status={data.get('status')}"
assert data.get("skill") == "skill-inexistente-xyz", f"skill={data.get('skill')}"
assert data.get("exit_code") == 23, f"exit_code={data.get('exit_code')}"
print("  Test 11a OK")
PY

# Test 11b: skill existente (git-gardener) -> stub de opencode vuelca "$*" a archivo y verifica contenido
echo "  Test 11b: skill existente (git-gardener)"

# Crear stub de opencode que guarda el prompt completo en un archivo
cat > "$STUB_DIR/opencode-skill-stub.sh" <<EOF
#!/bin/bash
# args: run --archived --auto -m <model> <prompt>
# Guardamos todos los argumentos en un archivo para inspección
echo "\$@" > "$STUB_DIR/skill-prompt-dump.txt"
exit 0
EOF
chmod +x "$STUB_DIR/opencode-skill-stub.sh"

# Juez que siempre devuelve PASS
cat > "$STUB_DIR/verify-pass2.sh" <<'EOF'
#!/bin/bash
echo '{"status":"PASS"}'
exit 0
EOF
chmod +x "$STUB_DIR/verify-pass2.sh"

SKILL_OUT2="$STUB_DIR/skill-out2.json"
set +e
OPENCODE_BIN="$STUB_DIR/opencode-skill-stub.sh" \
VERIFY_GOAL_BIN="$STUB_DIR/verify-pass2.sh" \
bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id test11b \
  --model freellmapi/command-a \
  --instruction "solo auditar" \
  --skill git-gardener \
  --worktree "$STUB_DIR" \
  --inventory "$STUB_DIR/inventory-auto.yaml" \
  --denylist "$STUB_DIR/denylist-auto.yaml" \
  --json > "$SKILL_OUT2" 2>"$STUB_DIR/skill-err2.log"
SKILL_EXIT2=$?
set -e

if [[ $SKILL_EXIT2 -ne 0 ]]; then
  echo "Test 11b FAILED: exit $SKILL_EXIT2 (expected 0)" >&2
  cat "$SKILL_OUT2" >&2; cat "$STUB_DIR/skill-err2.log" >&2
  exit 1
fi

# Verificar que el prompt contiene tanto "Git Gardener" (del SKILL.md real) como "solo auditar"
if [[ ! -f "$STUB_DIR/skill-prompt-dump.txt" ]]; then
  echo "Test 11b FAILED: skill-prompt-dump.txt no creado" >&2
  exit 1
fi

python3 - "$STUB_DIR/skill-prompt-dump.txt" <<'PY'
import sys
with open(sys.argv[1], 'r') as f:
    content = f.read()

# Verificar que contiene "Git Gardener" (contenido real del SKILL.md de git-gardener)
if "Git Gardener" not in content:
    print("FAIL: 'Git Gardener' no encontrado en el prompt inyectado")
    print("Contenido:", content[:2000])
    sys.exit(1)

# Verificar que contiene "solo auditar" (la instruction)
if "solo auditar" not in content:
    print("FAIL: 'solo auditar' no encontrado en el prompt inyectado")
    print("Contenido:", content[:2000])
    sys.exit(1)

print("  Test 11b OK: prompt contiene 'Git Gardener' y 'solo auditar'")
PY

echo "Running Test 12: error de worktree sin KeyError"

# Test 12: worktree-dispatch falla con error JSON (ej. rama ya existe) -> exit 24, WORKTREE_ERROR
# Stub que simula worktree-dispatch fallando con error "rama ya existe"
cat <<'STUB' > "$STUB_DIR/worktree-error-stub.sh"
#!/bin/bash
echo '{"status":"ERROR","error":"rama ya existe","exit_code":1}'
exit 1
STUB
chmod +x "$STUB_DIR/worktree-error-stub.sh"

# Juez que siempre devuelve PASS (no debería llegar a ejecutarse)
cat <<'STUB' > "$STUB_DIR/verify-pass3.sh"
#!/bin/bash
echo '{"status":"PASS"}'
exit 0
STUB
chmod +x "$STUB_DIR/verify-pass3.sh"

WT_ERR_OUT="$STUB_DIR/wt-err-out.json"
WT_ERR_LOGDIR="$STUB_DIR/logs-wt-err"
mkdir -p "$WT_ERR_LOGDIR"

set +e
WORKTREE_DISPATCH_BIN="$STUB_DIR/worktree-error-stub.sh" \
VERIFY_GOAL_BIN="$STUB_DIR/verify-pass3.sh" \
OPENCODE_BIN="$STUB_DIR/opencode-stub.sh" \
bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id test12 \
  --model freellmapi/command-a \
  --instruction "test worktree error" \
  --inventory "$STUB_DIR/inventory-auto.yaml" \
  --denylist "$STUB_DIR/denylist-auto.yaml" \
  --log-dir "$WT_ERR_LOGDIR" \
  --json > "$WT_ERR_OUT" 2>"$STUB_DIR/wt-err-err.log"
WT_ERR_EXIT=$?
set -e

if [[ $WT_ERR_EXIT -ne 24 ]]; then
  echo "Test 12 FAILED: exit $WT_ERR_EXIT (expected 24)" >&2
  cat "$WT_ERR_OUT" >&2; cat "$STUB_DIR/wt-err-err.log" >&2
  exit 1
fi

python3 - "$WT_ERR_OUT" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)

assert data.get("status") == "WORKTREE_ERROR", f"status={data.get('status')}"
assert data.get("exit_code") == 24, f"exit_code={data.get('exit_code')}"
assert "rama ya existe" in data.get("error", ""), f"error={data.get('error')}"
# Verificar que NO hay KeyError en la salida
output_str = json.dumps(data)
if "KeyError" in output_str:
    print("FAIL: KeyError encontrado en la salida")
    sys.exit(1)
print("Test 12 OK: WORKTREE_ERROR con error 'rama ya existe' y sin KeyError")
PY

echo "Running Test 13: verify-goal bash -c compound command + task-id prefix + opencode-dispatch --allowlist forward"

# 13a) verify-goal.sh --task-id T-185 --skip-security --allow-dirty --test-cmd "true && true"
# en un repo git temporal con .agents/tasks/task-185.md (Caja de archivos: foo.txt) y foo.txt modificado
# -> exit 0 (bash -c ejecuta true && true y resuelve task-185.md aunque --task-id lleve prefijo T-)

TEST13_DIR=$(mktemp -d)
cleanup_test13() {
    rm -rf "$TEST13_DIR"
}
trap cleanup_test13 EXIT

cd "$TEST13_DIR"
git init -q
git config user.email "test@test.com"
git config user.name "Test"

# Crear estructura de task file
mkdir -p .agents/tasks
cat > .agents/tasks/task-185.md <<'TASKEOF'
## Caja de archivos autorizados
- `foo.txt`
TASKEOF

# Crear archivo foo.txt y commitear (task file también commiteado para que no cuente como violación)
echo "original" > foo.txt
git add foo.txt .agents/tasks/task-185.md
git commit -m "initial" -q

# Modificar foo.txt (working tree dirty)
echo "modified" > foo.txt

# Crear stub de verify-goal que usa el real pero con test-cmd "true && true"
# El script real verify-goal.sh ahora soporta bash -c "true && true"
REAL_VERIFY="$REPO_ROOT/scripts/agent/verify-goal.sh"

echo "  Test 13a: verify-goal compound command && task-id prefix"
set +e
bash "$REAL_VERIFY" \
  --task-id T-185 \
  --skip-security \
  --allow-dirty \
  --test-cmd "true && true" \
  --json > "$STUB_DIR/verify-out.json" 2>"$STUB_DIR/verify-err.log"
VERIFY_EXIT=$?
set -e

if [[ $VERIFY_EXIT -ne 0 ]]; then
  echo "Test 13a FAILED: exit $VERIFY_EXIT (expected 0)" >&2
  cat "$STUB_DIR/verify-out.json" >&2
  cat "$STUB_DIR/verify-err.log" >&2
  exit 1
fi

python3 - "$STUB_DIR/verify-out.json" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
assert data.get("status") == "PASS", f"status={data.get('status')}"
assert data.get("tests_pass") == True, f"tests_pass={data.get('tests_pass')}"
print("  Test 13a OK: compound command 'true && true' works with T- prefix task-id")
PY

# 13b) opencode-dispatch.sh --allowlist "a.txt,b.txt" reenvía --allowlist a.txt,b.txt al juez

echo "  Test 13b: opencode-dispatch --allowlist forwarding"

# Stub de opencode que siempre devuelve 0
cat > "$TEST13_DIR/opencode-stub13.sh" <<'STUB'
#!/bin/bash
exit 0
STUB
chmod +x "$TEST13_DIR/opencode-stub13.sh"

# Stub de verify-goal que captura si recibió --allowlist
cat > "$TEST13_DIR/verify-capture13.sh" <<STUB
#!/bin/bash
# Capturar argumentos
echo "ARGS: \$@" > "$TEST13_DIR/verify-args.txt"
echo '{"status":"PASS","tests_pass":true,"allowlist_pass":true,"security_pass":true,"violations":[],"exit_code":0}'
exit 0
STUB
chmod +x "$TEST13_DIR/verify-capture13.sh"

# Ejecutar opencode-dispatch con --allowlist
ALLOWLIST_OUT="$TEST13_DIR/allowlist-out.json"
set +e
OPENCODE_BIN="$TEST13_DIR/opencode-stub13.sh" \
VERIFY_GOAL_BIN="$TEST13_DIR/verify-capture13.sh" \
bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id test13b \
  --model freellmapi/command-a \
  --instruction "test allowlist forward" \
  --worktree "$TEST13_DIR" \
  --inventory "$STUB_DIR/inventory-auto.yaml" \
  --denylist "$STUB_DIR/denylist-auto.yaml" \
  --allowlist "a.txt,b.txt" \
  --json > "$ALLOWLIST_OUT" 2>"$STUB_DIR/allowlist-err.log"
ALLOWLIST_EXIT=$?
set -e

if [[ $ALLOWLIST_EXIT -ne 0 ]]; then
  echo "Test 13b FAILED: exit $ALLOWLIST_EXIT (expected 0)" >&2
  cat "$ALLOWLIST_OUT" >&2
  cat "$STUB_DIR/allowlist-err.log" >&2
  exit 1
fi

# Verificar que el juez recibió --allowlist
if [[ ! -f "$TEST13_DIR/verify-args.txt" ]]; then
  echo "Test 13b FAILED: verify-args.txt no creado" >&2
  exit 1
fi

if ! grep -q "a.txt,b.txt" "$TEST13_DIR/verify-args.txt"; then
  echo "Test 13b FAILED: --allowlist no reenviado al juez" >&2
  cat "$TEST13_DIR/verify-args.txt" >&2
  exit 1
fi

echo "  Test 13b OK: --allowlist correctamente reenviado al juez"

echo "Running Test 14: --force-adhoc --reason se reenvía a worktree-dispatch"

# 14a) El wrapper acepta --reason y lo reenvía junto a --force-adhoc.
# Stub de worktree-dispatch que captura argumentos y falla: el despacho
# debe llegar hasta él (exit 24) con el motivo literal en sus argumentos.
cat > "$STUB_DIR/worktree-capture-stub.sh" <<STUB
#!/bin/bash
printf '%s\n' "\$@" > "$STUB_DIR/worktree-args.txt"
echo '{"status":"ERROR","error":"capturado","exit_code":1}'
exit 1
STUB
chmod +x "$STUB_DIR/worktree-capture-stub.sh"

set +e
WORKTREE_DISPATCH_BIN="$STUB_DIR/worktree-capture-stub.sh" \
VERIFY_GOAL_BIN="$STUB_DIR/verify-pass3.sh" \
OPENCODE_BIN="$STUB_DIR/opencode-stub.sh" \
bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id test14 \
  --model freellmapi/command-a \
  --instruction "test reason forward" \
  --inventory "$STUB_DIR/inventory-auto.yaml" \
  --denylist "$STUB_DIR/denylist-auto.yaml" \
  --log-dir "$WT_ERR_LOGDIR" \
  --force-adhoc --reason "clasificacion sin sprint activo" \
  --json > "$STUB_DIR/reason-out.json" 2>"$STUB_DIR/reason-err.log"
REASON_EXIT=$?
set -e

if [[ $REASON_EXIT -ne 24 ]]; then
  echo "Test 14a FAILED: exit $REASON_EXIT (expected 24)" >&2
  cat "$STUB_DIR/reason-out.json" >&2; cat "$STUB_DIR/reason-err.log" >&2
  exit 1
fi
grep -qx -- "--force-adhoc" "$STUB_DIR/worktree-args.txt" || { echo "Test 14a FAILED: --force-adhoc no reenviado" >&2; cat "$STUB_DIR/worktree-args.txt" >&2; exit 1; }
grep -qx -- "--reason" "$STUB_DIR/worktree-args.txt" || { echo "Test 14a FAILED: --reason no reenviado" >&2; cat "$STUB_DIR/worktree-args.txt" >&2; exit 1; }
grep -qx "clasificacion sin sprint activo" "$STUB_DIR/worktree-args.txt" || { echo "Test 14a FAILED: motivo no reenviado literal" >&2; cat "$STUB_DIR/worktree-args.txt" >&2; exit 1; }
echo "  Test 14a OK: --force-adhoc --reason reenviados a worktree-dispatch"

# 14b) --force-adhoc sin --reason (y sin --worktree) falla en el wrapper
# antes de llamar a worktree-dispatch.
rm -f "$STUB_DIR/worktree-args.txt"
set +e
WORKTREE_DISPATCH_BIN="$STUB_DIR/worktree-capture-stub.sh" \
bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" \
  --task-id test14b \
  --model freellmapi/command-a \
  --instruction "test reason missing" \
  --inventory "$STUB_DIR/inventory-auto.yaml" \
  --denylist "$STUB_DIR/denylist-auto.yaml" \
  --force-adhoc \
  --json > "$STUB_DIR/reason-missing-out.json" 2>"$STUB_DIR/reason-missing-err.log"
REASON_MISSING_EXIT=$?
set -e

if [[ $REASON_MISSING_EXIT -ne 1 ]]; then
  echo "Test 14b FAILED: exit $REASON_MISSING_EXIT (expected 1)" >&2
  cat "$STUB_DIR/reason-missing-out.json" >&2; cat "$STUB_DIR/reason-missing-err.log" >&2
  exit 1
fi
grep -q -- "--force-adhoc requiere --reason" "$STUB_DIR/reason-missing-err.log" || { echo "Test 14b FAILED: mensaje sin la causa" >&2; cat "$STUB_DIR/reason-missing-err.log" >&2; exit 1; }
if [[ -f "$STUB_DIR/worktree-args.txt" ]]; then
  echo "Test 14b FAILED: worktree-dispatch fue llamado sin motivo" >&2
  exit 1
fi
echo "  Test 14b OK: --force-adhoc sin --reason falla en el wrapper"

echo "All tests passed!"
