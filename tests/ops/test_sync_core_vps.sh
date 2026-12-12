#!/usr/bin/env bash
# test_sync_core_vps.sh — tests offline de scripts/ops/sync-core-vps.sh
# Usa stubs de ssh/rsync en PATH: nunca toca la red ni el VPS real.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/ops/sync-core-vps.sh"
TEMPLATE="$REPO_ROOT/templates/hermes/sync_agent_os_core.sh"
SKILL="$REPO_ROOT/.agents/skills/infisical-secrets/SKILL.md"

FAILED=0
pass() { echo "✅ PASS: $1"; }
fail() { echo "❌ FAIL: $1"; FAILED=$((FAILED + 1)); }

assert_contains() { # nombre, salida, patron
    if printf '%s' "$2" | grep -qF -- "$3"; then pass "$1"; else
        fail "$1 (no contiene: $3)"; printf '%s\n' "$2" | head -20
    fi
}

# --- Sintaxis ---------------------------------------------------------------
if bash -n "$SCRIPT" && bash -n "$TEMPLATE"; then
    pass "bash -n sync-core-vps.sh + plantilla"
else
    fail "bash -n"
fi

# --- parse_args: valores por defecto ----------------------------------------
out="$(bash -c "
  source '$SCRIPT'
  parse_args
  [ -n \"\$SSH_TARGET\" ] && tset=yes || tset=no
  echo \"branch=\$SYNC_BRANCH target_set=\$tset dry=\$DRY_RUN\""
)"
assert_contains "defaults branch=main + target por defecto" "$out" "branch=main target_set=yes dry=false"

# --- parse_args: opciones ----------------------------------------------------
out="$(bash -c "
  source '$SCRIPT'
  parse_args --dry-run --verify --skip-fleet --branch main --target stubhost
  echo \"branch=\$SYNC_BRANCH target=\$SSH_TARGET dry=\$DRY_RUN verify=\$VERIFY fleet=\$SKIP_FLEET\""
)"
assert_contains "parse_args opciones" "$out" "branch=main target=stubhost dry=true verify=true fleet=true"

# --- parse_args: --help y opción desconocida ---------------------------------
out="$(bash -c "source '$SCRIPT'; parse_args --help" 2>&1)"
assert_contains "--help muestra Uso" "$out" "Uso: scripts/ops/sync-core-vps.sh"

if bash -c "source '$SCRIPT'; parse_args --no-existe" >/dev/null 2>&1; then
    fail "opción desconocida debe fallar"
else
    pass "opción desconocida falla"
fi

# --- Plantilla: rama parametrizable, sin multi-agent fijo --------------------
for pat in 'AGENT_OS_SYNC_BRANCH:-main' 'git checkout "${SYNC_BRANCH}"' 'working tree con cambios sin commitear' '.local/bin'; do
    if grep -qF -- "$pat" "$TEMPLATE"; then pass "plantilla contiene: $pat"; else fail "plantilla sin: $pat"; fi
done
if grep -qE 'git (fetch|pull).*origin multi-agent' "$TEMPLATE"; then
    fail "plantilla no debe pinchar multi-agent"
else
    pass "plantilla sin pin a multi-agent"
fi

# --- Skill promocionada: sección 0 + corrección de agnosticismo --------------
for pat in 'Verificar / Instalar CLI (primer paso obligatorio)' 'Endpoint y salud: resolver desde fleet.yaml'; do
    if grep -qF -- "$pat" "$SKILL"; then pass "skill contiene: $pat"; else fail "skill sin: $pat"; fi
done

# --- Stubs ssh/rsync ----------------------------------------------------------
STUB_DIR="$(mktemp -d)"
STUB_LOG="$STUB_DIR/calls.log"
export STUB_LOG
printf '#!/usr/bin/env bash\necho "SSH $*" >> "$STUB_LOG"\nexit 0\n' > "$STUB_DIR/ssh"
printf '#!/usr/bin/env bash\necho "RSYNC $*" >> "$STUB_LOG"\nexit 0\n' > "$STUB_DIR/rsync"
chmod +x "$STUB_DIR/ssh" "$STUB_DIR/rsync"
trap 'rm -rf "$STUB_DIR"' EXIT

# --- Dry-run: imprime comandos y NO ejecuta los stubs -------------------------
: > "$STUB_LOG"
out="$(cd "$REPO_ROOT" && PATH="$STUB_DIR:$PATH" bash "$SCRIPT" --dry-run --verify --target stubhost 2>&1)"
assert_contains "dry-run anuncia rama main" "$out" "rama main"
assert_contains "dry-run despliega plantilla" "$out" "templates/hermes/sync_agent_os_core.sh"
assert_contains "dry-run fija AGENT_OS_SYNC_BRANCH=main" "$out" "AGENT_OS_SYNC_BRANCH="
assert_contains "dry-run menciona fleet.yaml" "$out" "fleet.yaml"
if [ -s "$STUB_LOG" ]; then
    fail "dry-run no debe ejecutar ssh/rsync"; cat "$STUB_LOG"
else
    pass "dry-run no ejecuta ssh/rsync (stubs intactos)"
fi

# --- Modo real con stubs: ejecuta plantilla + sync + verify -------------------
: > "$STUB_LOG"
out="$(cd "$REPO_ROOT" && PATH="$STUB_DIR:$PATH" bash "$SCRIPT" --verify --target stubhost 2>&1)"
log="$(cat "$STUB_LOG")"
assert_contains "stub rsync plantilla" "$log" "sync_agent_os_core.sh"
assert_contains "stub ssh sync con rama main" "$log" "AGENT_OS_SYNC_BRANCH='main'"
assert_contains "stub ssh verify VERSION" "$log" "VERSION"
assert_contains "salida completado" "$out" "Sync-core-vps completado en stubhost (rama main)"

# --- --skip-fleet: no copia fleet.yaml ----------------------------------------
: > "$STUB_LOG"
out="$(cd "$REPO_ROOT" && PATH="$STUB_DIR:$PATH" bash "$SCRIPT" --skip-fleet --target stubhost 2>&1)"
assert_contains "skip-fleet anunciado" "$out" "no se copia fleet.yaml"
if grep -q "config/fleet.yaml" "$STUB_LOG"; then
    fail "skip-fleet no debe rsync fleet.yaml"
else
    pass "skip-fleet no rsync fleet.yaml"
fi

if [ "$FAILED" -eq 0 ]; then
    echo "✅ Todos los tests pasaron."
    exit 0
else
    echo "❌ $FAILED test(s) fallaron."
    exit 1
fi
