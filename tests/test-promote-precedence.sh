#!/usr/bin/env bash
# tests/test-promote-precedence.sh — Precedencia §8.2/§11.1 en promote (T-283)
# Casos: (1) sin gate ni merge-conditional -> FAIL; (2) con --merge-conditional
# y PASS -> procede; (3) con --decision-gate-approved -> procede;
# (4) staging-gate sigue exigiendo --decision-gate-approved.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
PROMOTE="$ROOT/scripts/agent/promote-to-main.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok(){ PASS=$((PASS+1)); echo "  ✅ PASS: $1"; }
ko(){ FAIL=$((FAIL+1)); echo "  ❌ FAIL: $1"; }
# Fixture: repo mínimo con árbol limpio y promote real copiado.
R="$TMP/repo"; mkdir -p "$R/scripts/agent/lib" "$R/tests"
cp "$PROMOTE" "$R/scripts/agent/promote-to-main.sh"
cp "$ROOT/scripts/agent/merge-conditional.sh" "$R/scripts/agent/merge-conditional.sh" 2>/dev/null || true
cp "$ROOT/scripts/agent/lib/integration-profile.py" "$R/scripts/agent/lib/integration-profile.py" 2>/dev/null || true
# Stubs deterministas en el fixture: validate pasa siempre.
printf '#!/usr/bin/env bash\nexit 0\n' > "$R/tests/validate-control-plane.sh"; chmod +x "$R/tests/validate-control-plane.sh"
# Stub de merge-conditional PASS controlable por env del fixture.
cat > "$R/scripts/agent/merge-conditional.sh" <<'EOF'
#!/usr/bin/env bash
printf '{"task_id":"%s","status":"%s"}\n' "${2:-T-900}" "${MC_STUB_STATUS:-PASS}"
[ "${MC_STUB_STATUS:-PASS}" = PASS ]
EOF
chmod +x "$R/scripts/agent/merge-conditional.sh"
cd "$R"; git init -q -b main; git config user.email t@t; git config user.name T
git add -A; git commit -qm fixture
run_promote(){ # args...
  ( cd "$R" && bash "$R/scripts/agent/promote-to-main.sh" "$@" --dry-run 2>&1 )
}
echo "== (1) a main sin gate ni merge-conditional -> FAIL =="
OUT="$(run_promote --target main)"; RC=$?
[ $RC -ne 0 ] && ok "exit=$RC" || ko "exit=0 OUT=$OUT"

echo "== (2) a main con --merge-conditional y PASS -> procede (compuerta declarada) =="
OUT="$(MC_STUB_STATUS=PASS run_promote --target main --merge-conditional --task-id T-900)"; RC=$?
printf '%s' "$OUT" | grep -qi 'merge-conditional' && ok "compuerta merge-conditional declarada (rc=$RC)" || ko "rc=$RC OUT=$(printf '%s' "$OUT" | tail -3)"

echo "== (3) a main con --decision-gate-approved -> procede =="
OUT="$(run_promote --target main --decision-gate-approved)"; RC=$?
printf '%s' "$OUT" | grep -qi 'compuerta aplicada: decision-gate' && ok "vía humana declarada (rc=$RC)" || ko "rc=$RC OUT=$(printf '%s' "$OUT" | tail -3)"

echo "== (4) staging-gate sin aprobación -> sigue FAIL =="
mkdir -p "$R/.agents/config"
FIXTURE_NAME="$(basename "$R")"
cat > "$R/.agents/config/satellites.yaml" <<EOF
version: "1.0"
satellites:
  $FIXTURE_NAME:
    path: ~/Proyectos/$FIXTURE_NAME
    route: auto
    integration:
      profile: staging-gate
      target_branch: main
      staging_branch: staging
      merge: direct
      strategy: ff-only
      gates: [ci, verify-goal, decision-gate]
EOF
git -C "$R" add -A && git -C "$R" commit -qm satellites-fixture
OUT="$(cd "$R" && bash scripts/agent/promote-to-main.sh --profile staging-gate --source main --target staging --dry-run 2>&1)"; RC=$?
printf '%s' "$OUT" | grep -qi 'staging-gate' && ok "staging-gate exige gate (rc=$RC)" || ko "rc=$RC OUT=$(printf '%s' "$OUT" | tail -3)"

echo "RESULT: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
