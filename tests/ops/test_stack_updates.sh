#!/usr/bin/env bash
# test_stack_updates.sh — tests para adaptadores deterministas por clase
# Incluye --check y --apply simulados con stubs.

set -euo pipefail

REPO_ROOT="${REPO_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
EXPECTED_DIR="$REPO_ROOT/tests/expected"

# Token simulado para comandos coolify (Infisical token)
export INFISICAL_TOKEN="test"

FAILED=0
run_test() {
  local name="$1"
  local cmd="$2"
  local expected_file="$3"

  echo "🧪 Test: $name"
  if diff -u "$EXPECTED_DIR/$expected_file" <(eval "$cmd") >/dev/null 2>&1; then
    echo "✅ PASS: $name"
  else
    echo "❌ FAIL: $name"
    echo "Expected ($EXPECTED_DIR/$expected_file):"
    cat "$EXPECTED_DIR/$expected_file"
    echo ""
    echo "Got (from command):"
    eval "$cmd" || true
    FAILED=$((FAILED+1))
  fi
}

run_test "coolify-service --check" \
  "bash $REPO_ROOT/scripts/ops/stack-update-coolify.sh --check" \
  "coolify_check.json"

run_test "docker-service --check" \
  "bash $REPO_ROOT/scripts/ops/stack-update-docker.sh --check" \
  "docker_check.json"

run_test "local-package --check" \
  "bash $REPO_ROOT/scripts/ops/stack-update-local.sh --check" \
  "local_check.json"

run_test "coolify-service --apply" \
  "bash $REPO_ROOT/scripts/ops/stack-update-coolify.sh --apply --target v0.167.26 --confirm" \
  "coolify_apply.json"

run_test "coolify-service --rollback" \
  "bash $REPO_ROOT/scripts/ops/stack-update-coolify.sh --rollback" \
  "coolify_rollback.json"

run_test "local-package --apply" \
  "bash $REPO_ROOT/scripts/ops/stack-update-local.sh --apply --target 0.45.21 --confirm" \
  "local_apply.json"

if [ "$FAILED" -eq 0 ]; then
  echo "✅ Todos los tests pasaron."
  exit 0
else
  echo "❌ $FAILED tests fallaron."
  exit 1
fi
