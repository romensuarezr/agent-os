#!/bin/bash
# Deterministic test for orchestration delegation requirements (Task-285)

set -euo pipefail

# Resolve repo root relative to this script (portable on Linux/macOS)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Function to check if a file contains a specific assertion (case-insensitive optional)
check_file_contains() {
    local file="$1"
    local assertion="$2"
    local case_insensitive="${3:-false}"
    if [[ "$case_insensitive" == "true" ]]; then
        grep -q -i -- "$assertion" "$file"
    else
        grep -q -- "$assertion" "$file"
    fi
}

SKILL_FILE="$REPO_ROOT/.agents/skills/orchestrator/SKILL.md"
DISPATCH_SCRIPT="$REPO_ROOT/scripts/agent/opencode-dispatch.sh"
INVENTORY_FILE="$REPO_ROOT/.agents/config/model-inventory.yaml"
DENYLIST_FILE="$REPO_ROOT/.agents/config/model-denylist.yaml"

# ---------------------------------------------------------------------------
# Requirement 1: SKILL.md must expressly prohibit session subagents for sprint tasks
# ---------------------------------------------------------------------------
echo "Checking requirement 1: Session subagents prohibited for sprint tasks..."

if [[ ! -f "$SKILL_FILE" ]]; then
    echo "FAIL: SKILL.md not found at $SKILL_FILE"
    exit 1
fi

if ! check_file_contains "$SKILL_FILE" "subagentes de sesión"; then
    echo "FAIL: SKILL.md does not expressly prohibit session subagents for sprint tasks"
    exit 1
fi

if ! check_file_contains "$SKILL_FILE" "prohibida" true; then
    echo "FAIL: SKILL.md does not contain explicit prohibition language for session subagents"
    exit 1
fi

if ! check_file_contains "$SKILL_FILE" "estrictamente prohibido" true; then
    echo "FAIL: SKILL.md does not contain 'estrictamente prohibido' language for session subagents"
    exit 1
fi

echo "PASS: Session subagents prohibition verified"

# ---------------------------------------------------------------------------
# Requirement 2: opencode-dispatch.sh must be the canonical and unique
#              delegation path with live inventory model (tool_ok ≤7d ∧
#              outside denylist)
# ---------------------------------------------------------------------------
echo "Checking requirement 2: Canonical delegation path with live inventory model..."

if [[ ! -f "$DISPATCH_SCRIPT" ]]; then
    echo "FAIL: opencode-dispatch.sh script not found at $DISPATCH_SCRIPT"
    exit 1
fi

# Check that the script references the inventory file
if ! check_file_contains "$DISPATCH_SCRIPT" "model-inventory.yaml"; then
    echo "FAIL: opencode-dispatch.sh does not reference model-inventory.yaml"
    exit 1
fi

# Extract MAX_AGE_DAYS default from opencode-dispatch.sh (supports both
# `MAX_AGE_DAYS=7` and `MAX_AGE_DAYS=${MAX_AGE_DAYS:-7}` forms).
MAX_AGE_DEFAULT=$(grep -oE 'MAX_AGE_DAYS=[^[:space:]]*:-?([0-9]+)' "$DISPATCH_SCRIPT" \
    | grep -oE '[0-9]+$' | head -n1 || true)
if [[ -z "$MAX_AGE_DEFAULT" ]]; then
    MAX_AGE_DEFAULT=$(grep -oE 'MAX_AGE_DAYS=[0-9]+' "$DISPATCH_SCRIPT" | cut -d= -f2 | head -n1 || true)
fi
if [[ -z "$MAX_AGE_DEFAULT" ]]; then
    echo "FAIL: MAX_AGE_DAYS parameter not found in opencode-dispatch.sh"
    exit 1
fi

if [[ "$MAX_AGE_DEFAULT" -gt 7 ]]; then
    echo "FAIL: MAX_AGE_DAYS default ($MAX_AGE_DEFAULT) exceeds 7 days requirement"
    exit 1
fi

# Check that the script references a denylist
if ! check_file_contains "$DISPATCH_SCRIPT" "model-denylist.yaml"; then
    echo "FAIL: opencode-dispatch.sh does not reference model-denylist.yaml"
    exit 1
fi

# Check that SKILL.md declares opencode-dispatch.sh as canonical delegation
if ! check_file_contains "$SKILL_FILE" "scripts/agent/opencode-dispatch.sh"; then
    echo "FAIL: SKILL.md does not declare opencode-dispatch.sh as canonical delegation"
    exit 1
fi

if ! check_file_contains "$SKILL_FILE" "vía canónica y única de delegación" true; then
    echo "FAIL: SKILL.md does not declare opencode-dispatch.sh as unique canonical delegation"
    exit 1
fi

# Check that the inventory is present and contains models with tool_ok status
echo "Checking inventory for valid models..."
if [[ ! -f "$INVENTORY_FILE" ]]; then
    echo "FAIL: model-inventory.yaml not found at $INVENTORY_FILE"
    exit 1
fi

VALID_MODEL_COUNT=$(grep -c "status: tool_ok" "$INVENTORY_FILE" || true)
# grep -c returns "0" on no match but exits 1; normalize.
VALID_MODEL_COUNT="${VALID_MODEL_COUNT:-0}"

if [[ "$VALID_MODEL_COUNT" -eq 0 ]]; then
    echo "FAIL: No models with tool_ok status found in inventory"
    exit 1
fi

echo "INFO: Found $VALID_MODEL_COUNT models with tool_ok status in inventory"

# Check that the script validates MAX_AGE_DAYS <= 7
if ! grep -q "MAX_AGE_DAYS.*7" "$DISPATCH_SCRIPT"; then
    echo "FAIL: opencode-dispatch.sh does not enforce 7-day max age"
    exit 1
fi

echo "PASS: Canonical delegation path with live inventory model verified"

# ---------------------------------------------------------------------------
# Requirement 3: direct mode must NEVER be auto-applicable by threshold;
#                requires mandatory human stop and explicit authorization
# ---------------------------------------------------------------------------
echo "Checking requirement 3: direct mode requires human stop and explicit authorization..."

# Check that direct mode is NOT auto-applicable by threshold:
# The SKILL.md must declare that the direct mode is NEVER auto-applicable
# by file-count threshold (the old behavior was "auto-aplicable por umbral").
if ! check_file_contains "$SKILL_FILE" "NUNCA es auto-aplicable por umbral" true; then
    echo "FAIL: SKILL.md does not declare that direct is never auto-applicable by threshold"
    exit 1
fi

# And it must NOT contain the old positive declaration.
if check_file_contains "$SKILL_FILE" "direct.*auto-aplicable por umbral" true; then
    echo "FAIL: SKILL.md states direct mode is auto-applicable by threshold"
    exit 1
fi

# Check that direct mode requires human stop (account for markdown line breaks)
# The markdown has "parada obligatoria al operador\nhumano" on consecutive lines,
# so we only require the part before the break.
if ! check_file_contains "$SKILL_FILE" "parada obligatoria al operador" true; then
    echo "FAIL: SKILL.md does not require mandatory human stop for direct mode"
    exit 1
fi

# Check that direct mode requires explicit registered authorization
if ! check_file_contains "$SKILL_FILE" "autorización explícita registrada" true; then
    echo "FAIL: SKILL.md does not require explicit registered authorization for direct mode"
    exit 1
fi

echo "PASS: direct mode human stop and authorization requirements verified"

# ---------------------------------------------------------------------------
# Requirement 4: fail-closed behavior when no model with tool_ok ≤7d available
# ---------------------------------------------------------------------------
echo "Checking requirement 4: fail-closed behavior when no model available..."

# Check that SKILL.md declares fail-closed behavior
if ! check_file_contains "$SKILL_FILE" "fail-closed" true; then
    echo "FAIL: SKILL.md does not declare fail-closed behavior"
    exit 1
fi

# Check that SKILL.md declares no silent fallback when no model available
if ! check_file_contains "$SKILL_FILE" "sin fallback silencioso" true; then
    echo "FAIL: SKILL.md does not declare no silent fallback when no model available"
    exit 1
fi

echo "PASS: fail-closed behavior verified"

echo "All requirements verified successfully."
exit 0