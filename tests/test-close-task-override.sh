#!/usr/bin/env bash
# ==============================================================================
# tests/test-close-task-override.sh — Suite para --override-reason en close-task.sh (T-289)
# ==============================================================================
# Cubre:
#   - SIN_REVISOR bloquea sin --override-reason
#   - SIN_REVISOR permite con --override-reason "motivo" + registra en bypass-ledger.jsonl
# ==============================================================================

set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
CLOSE_TASK="$ROOT/scripts/agent/close-task.sh"
DELIBERATE="$ROOT/scripts/agent/deliberate-plan.sh"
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
  mkdir -p "$r/docs/sprints" "$r/.agents/tasks" "$r/.agents/context" "$r/scripts/agent" "$r/scripts/agent/lib"
  # Copiar scripts necesarios
  cp "$CLOSE_TASK" "$r/scripts/agent/close-task.sh"; chmod +x "$r/scripts/agent/close-task.sh"
  cp "$DELIBERATE" "$r/scripts/agent/deliberate-plan.sh"; chmod +x "$r/scripts/agent/deliberate-plan.sh"
  cp "$ROOT/scripts/agent/lib/log-bypass.sh" "$r/scripts/agent/lib/log-bypass.sh"
  cp "$ROOT/scripts/agent/lib/verify-commit.sh" "$r/scripts/agent/lib/verify-commit.sh"
  cp "$ROOT/scripts/agent/lib/locator-hygiene.sh" "$r/scripts/agent/lib/locator-hygiene.sh"
  cp "$ROOT/scripts/agent/lib/cli-help.sh" "$r/scripts/agent/lib/cli-help.sh"
  cp "$ROOT/scripts/agent/design-digest.sh" "$r/scripts/agent/design-digest.sh"; chmod +x "$r/scripts/agent/design-digest.sh"
  # AÑADIDO: cd al repo temporal para que git rev-parse resuelva aquí (no en el repo principal)
  cd "$r"
}

# Resto de las suites (T1–T7) usando cd "$r" como raíz
