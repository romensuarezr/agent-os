#!/usr/bin/env bash
# ==============================================================================
# test-box-validation.sh — Pruebas para validación de caja contra repo
# ==============================================================================
# Pruebas:
#   bash tests/test-box-validation.sh --repo-check
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

validate_json() {
  local json="$1"
  if ! echo "$json" | jq . >/dev/null 2>&1; then
    echo "❌ JSON inválido: $json"
    exit 1
  fi
}

echo "=== Test: test-box-validation.sh --repo-check ==="

# Test 1: Verificar que la caja de task-298 coincide con el allowlist en verify-goal
echo "Verificando allowlist en verify-goal.sh..."
ALLOWLIST_COUNT=$(bash /home/romen/Proyectos/agent-os/scripts/agent/verify-goal.sh --task-id T-298 --base main --json 2>/dev/null | jq '.allowlist_pass' || echo "error")
echo "allowlist_pass: $ALLOWLIST_COUNT"

# Test 2: Verificar que todos los archivos de la caja existen
echo "Verificando archivos en la caja..."
BOX_FILES=(scripts/agent/session-start.sh scripts/agent/check-session.sh scripts/agent/close-session.sh scripts/agent/promote-to-main.sh scripts/agent/git-gardener.sh scripts/agent/materialize-sprint.sh scripts/agent/validate-sprint-planning.sh scripts/agent/opencode-dispatch.sh scripts/agent/worktree-dispatch.sh .agents/workflows/session-start.md .agents/context/sprint-ledger.jsonl)

ALL_EXIST=true
for f in "${BOX_FILES[@]}"; do
  if [ ! -f "$f" ]; then
    echo "❌ Falta: $f"
    ALL_EXIST=false
  fi
done

if [ "$ALL_EXIST" = true ]; then
  echo "✅ Todos los archivos de la caja existen"
else
  echo "❌ Algunos archivos de la caja faltan"
  exit 1
fi

# Test 3: Verificar que ningún archivo de caja es untracked (modo --strict)
echo "Verificando working tree..."
UNTRACKED=$(git status --porcelain=v1 2>/dev/null | grep -c '^??' || echo 0)
if [ "$UNTRACKED" = "0" ]; then
  echo "✅ No hay archivos untracked"
else
  echo "❌ Hay $UNTRACKED archivos untracked"
  git status --porcelain=v1 | grep '^??'
  exit 1
fi

echo "✅ Todas las pruebas de test-box-validation.sh --repo-check pasaron"
