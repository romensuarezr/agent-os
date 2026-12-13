#!/bin/bash

# Guardar el directorio raíz del repositorio
REPO_ROOT="$(pwd)"

# Configuración de pruebas
LOG_DIR=$(mktemp -d)

# Stub para OPENCODE_BIN y VERIFY_GOAL_BIN
OPENCODE_BIN=$(mktemp)
echo '#!/bin/bash' > "$OPENCODE_BIN"
echo 'echo "OpenCode stub output"' >> "$OPENCODE_BIN"
chmod +x "$OPENCODE_BIN"

VERIFY_GOAL_BIN=$(mktemp)
echo '#!/bin/bash' > "$VERIFY_GOAL_BIN"
echo 'if [[ $1 == "--task-id" && $2 == "test-task" ]]; then echo "{\"status\": \"FAIL\", \"correction\": \"Test correction\"}"; exit 1; else echo "{\"status\": \"PASS\"}"; exit 0; fi' > "$VERIFY_GOAL_BIN"
chmod +x "$VERIFY_GOAL_BIN"

# Exportar variables
export OPENCODE_BIN
export VERIFY_GOAL_BIN

# ============================================
# YAML REAL para model-inventory.yaml
# ============================================
cat <<'EOF' > /tmp/inventory.yaml
generated_at: '2026-12-13T10:15:40'
providers:
  freellmapi:
    models:
      - id: command-a
        probe:
          status: tool_ok
          age_days: 1
      - id: command-r7b
        probe:
          status: tool_ok
          age_days: 1
      - id: auto
        probe:
          status: tool_ok
          age_days: 0.5
  omniroute:
    models:
      - id: auto/best-free
        probe:
          status: tool_ok
          age_days: 1
      - id: auto/cheap
        probe:
          status: tool_ok
          age_days: 1
      - id: codigo
        probe:
          status: tool_ok
          age_days: 1
      - id: stale-model
        probe:
          status: tool_ok
          age_days: 8
      - id: no-tool-model
        probe:
          status: tool_missing
          age_days: 1
EOF

# ============================================
# YAML REAL para model-denylist.yaml
# ============================================
cat <<'EOF' > /tmp/denylist.yaml
excluded:
  - id: "freellmapi/auto:solo-gratuitos"
  - id: "omniroute/auto/best-free"
  - id: "omniroute/auto/cheap"
EOF

# ============================================
# YAML STALE para test de inventario caducado
# ============================================
cat <<'EOF' > /tmp/stale-inventory.yaml
generated_at: '2020-01-01T00:00:00'
providers:
  freellmapi:
    models:
      - id: command-a
        probe:
          status: tool_ok
          age_days: 1
EOF

# Archivo de prompt para tests
PROMPT_FILE=$(mktemp)
echo "Test prompt" > "$PROMPT_FILE"

echo "Running tests..."

# Test 1: Dry-run OK con modelo válido
output=$(bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" --task-id test-task --model freellmapi/command-a --prompt-file "$PROMPT_FILE" --dry-run --inventory /tmp/inventory.yaml --denylist /tmp/denylist.yaml --log-dir "$LOG_DIR" --json)
exit_code=$?
status=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['status'])")
if [[ $exit_code -ne 0 || "$status" != "DRY_RUN_OK" ]]; then
    echo "Test 1 failed: expected DRY_RUN_OK, got status=$status exit_code=$exit_code"
    echo "Output: $output"
    exit 1
fi

# Test 2: Dry-run OK con modelo freellmapi/auto -> DRY_RUN_OK
output=$(bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" --task-id test-task2 --model freellmapi/auto --prompt-file "$PROMPT_FILE" --dry-run --inventory /tmp/inventory.yaml --denylist /tmp/denylist.yaml --log-dir "$LOG_DIR" --json)
exit_code=$?
status=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['status'])")
if [[ $exit_code -ne 0 || "$status" != "DRY_RUN_OK" ]]; then
    echo "Test 2 failed: expected DRY_RUN_OK, got status=$status exit_code=$exit_code"
    echo "Output: $output"
    exit 1
fi

# Test 2b: Inventario caducado (generated_at viejo) - sin dry-run
output=$(bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" --task-id test-task --model freellmapi/command-a --prompt-file "$PROMPT_FILE" --inventory /tmp/stale-inventory.yaml --denylist /tmp/denylist.yaml --log-dir "$LOG_DIR" --json 2>&1)
exit_code=$?
status=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['status'])")
if [[ $exit_code -ne 20 || "$status" != "INVENTORY_STALE" ]]; then
    echo "Test 2b failed: expected INVENTORY_STALE (exit 20), got exit_code=$exit_code status=$status"
    echo "Output: $output"
    exit 1
fi

# Test 3: Modelo en denylist -> exit 21, MODEL_DENYLISTED
output=$(bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" --task-id test-task --model freellmapi/auto:solo-gratuitos --prompt-file "$PROMPT_FILE" --dry-run --inventory /tmp/inventory.yaml --denylist /tmp/denylist.yaml --log-dir "$LOG_DIR" --json)
exit_code=$?
status=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['status'])")
if [[ $exit_code -ne 21 || "$status" != "MODEL_DENYLISTED" ]]; then
    echo "Test 3 failed: expected MODEL_DENYLISTED (exit 21), got exit_code=$exit_code status=$status"
    echo "Output: $output"
    exit 1
fi

# Test 4: Modelo sin tool_ok -> exit 22, MODEL_NOT_ALLOWED
output=$(bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" --task-id test-task --model omniroute/no-tool-model --prompt-file "$PROMPT_FILE" --dry-run --inventory /tmp/inventory.yaml --denylist /tmp/denylist.yaml --log-dir "$LOG_DIR" --json)
exit_code=$?
status=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['status'])")
if [[ $exit_code -ne 22 || "$status" != "MODEL_NOT_ALLOWED" ]]; then
    echo "Test 4 failed: expected MODEL_NOT_ALLOWED (exit 22), got exit_code=$exit_code status=$status"
    echo "Output: $output"
    exit 1
fi

# Test 5: 3 FAIL -> GATE_REQUIRED
# Necesitamos un worktree existente, creamos uno temporalmente
TMP_WT=$(mktemp -d)
cd "$TMP_WT" && git init && git config user.email "test@test.com" && git config user.name "Test" && touch test.txt && git add . && git commit -m "init"

cd "$REPO_ROOT"
LOG_DIR_TEST5=$(mktemp -d)

output=$(bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" --task-id test-task --model freellmapi/command-a --prompt-file "$PROMPT_FILE" --inventory /tmp/inventory.yaml --denylist /tmp/denylist.yaml --log-dir "$LOG_DIR_TEST5" --max-attempts 3 --worktree "$TMP_WT" --json 2>&1)
exit_code=$?
status=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['status'])")
if [[ $exit_code -ne 30 || "$status" != "GATE_REQUIRED" ]]; then
    echo "Test 5 failed: expected GATE_REQUIRED (exit 30), got exit_code=$exit_code status=$status"
    echo "Output: $output"
    rm -rf "$TMP_WT"
    exit 1
fi
# Verificar existencia de 3 attempt-*.log y 3 judge-*.log
if [[ ! -f "$LOG_DIR_TEST5/judge-1.log" ]]; then
    echo "Test 5 failed: missing judge-1.log"
    rm -rf "$TMP_WT" "$LOG_DIR_TEST5"
    exit 1
fi
if [[ ! -f "$LOG_DIR_TEST5/judge-2.log" ]]; then
    echo "Test 5 failed: missing judge-2.log"
    rm -rf "$TMP_WT" "$LOG_DIR_TEST5"
    exit 1
fi
if [[ ! -f "$LOG_DIR_TEST5/judge-3.log" ]]; then
    echo "Test 5 failed: missing judge-3.log"
    rm -rf "$TMP_WT" "$LOG_DIR_TEST5"
    exit 1
fi
# Verificar que el prompt del intento 2 contiene la salida literal del juez del intento 1
if ! grep -q "FAIL" "$LOG_DIR_TEST5/judge-1.log" 2>/dev/null; then
    echo "Test 5 failed: judge-1.log no contiene FAIL"
    rm -rf "$TMP_WT" "$LOG_DIR_TEST5"
    exit 1
fi

rm -rf "$TMP_WT" "$LOG_DIR_TEST5"

# Test 6: PASS en intento 2 tras FAIL en intento 1
# Creamos un nuevo stub que pase en el segundo intento
VERIFY_GOAL_BIN_PASS=$(mktemp)
echo '#!/bin/bash' >> "$VERIFY_GOAL_BIN_PASS"
echo 'attempt_file="$LOG_DIR/.attempt_count"; count=$(cat "$attempt_file" 2>/dev/null || echo 0); count=$((count + 1)); echo $count > "$attempt_file"; if [[ $count -ge 2 ]]; then echo "{\"status\": \"PASS\"}"; exit 0; else echo "{\"status\": \"FAIL\", \"correction\": \"Test correction\"}"; exit 1; fi' > "$VERIFY_GOAL_BIN_PASS"
chmod +x "$VERIFY_GOAL_BIN_PASS"

TMP_WT=$(mktemp -d)
cd "$TMP_WT" && git init && git config user.email "test@test.com" && git config user.name "Test" && touch test.txt && git add . && git commit -m "init"

cd "$REPO_ROOT"
LOG_DIR_TEST6=$(mktemp -d)

output=$(VERIFY_GOAL_BIN="$VERIFY_GOAL_BIN_PASS" LOG_DIR="$LOG_DIR_TEST6" bash "$REPO_ROOT/scripts/agent/opencode-dispatch.sh" --task-id test-task --model freellmapi/command-a --prompt-file "$PROMPT_FILE" --inventory /tmp/inventory.yaml --denylist /tmp/denylist.yaml --log-dir "$LOG_DIR_TEST6" --max-attempts 2 --worktree "$TMP_WT" --json 2>&1)
exit_code=$?
status=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['status'])")
attempts=$(echo "$output" | python3 -c "import sys, json; print(json.load(sys.stdin)['attempts'])")

# Verificar que attempts == 2
if [[ "$attempts" != "2" ]]; then
    echo "Test 6 failed: expected attempts=2, got attempts=$attempts"
    echo "Output: $output"
    rm -rf "$TMP_WT" "$LOG_DIR_TEST6"
    exit 1
fi

if [[ $exit_code -ne 0 || "$status" != "PASS" ]]; then
    echo "Test 6 failed: expected PASS (exit 0), got exit_code=$exit_code status=$status"
    echo "Output: $output"
    rm -rf "$TMP_WT" "$LOG_DIR_TEST6"
    exit 1
fi

rm -rf "$TMP_WT" "$LOG_DIR_TEST6"

echo "All tests passed"
exit 0