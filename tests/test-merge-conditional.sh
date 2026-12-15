#!/usr/bin/env bash
# tests/test-merge-conditional.sh — Régimen A en código (T-282)
# Rojo→verde por condición: cada ausencia -> FAIL nombrando la condición;
# fixture completo -> PASS; sin gh/red -> FAIL fail-closed.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
MC="$ROOT/scripts/agent/merge-conditional.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok(){ PASS=$((PASS+1)); echo "  ✅ PASS: $1"; }
ko(){ FAIL=$((FAIL+1)); echo "  ❌ FAIL: $1"; }
# --- stub gh: verde o rojo según MC_GH_MODE ---
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'EOF'
#!/usr/bin/env bash
cat <<JSON
[{"name":"CI","state":"COMPLETED","conclusion":"${MC_GH_MODE:-SUCCESS}"}]
JSON
EOF
chmod +x "$TMP/bin/gh"
# --- repo fixture: base con plan T-900 (caja: cambio.txt + tests/) ---
R="$TMP/repo"; mkdir -p "$R/.agents/tasks" "$R/docs/sprints" "$R/tests" "$R/scripts/agent"
cp "$ROOT/scripts/agent/verify-goal.sh" "$ROOT/scripts/agent/security-scan.sh" "$R/scripts/agent/" 2>/dev/null || true
cp "$MC" "$R/scripts/agent/merge-conditional.sh"
mkdir -p "$R/scripts/agent/lib"; cp "$ROOT"/scripts/agent/lib/*.sh "$R/scripts/agent/lib/" 2>/dev/null || true
cd "$R"; git init -q -b main; git config user.email t@t; git config user.name T
cat > .agents/tasks/task-900.md <<'EOF'
# Task-900
## Caja de archivos
- `cambio.txt`
- `tests/test-x.sh`
- `scripts/agent/merge-conditional.sh`
## Dependencias
- **Dependencias**: —
EOF
printf '# Research\n' > docs/sprints/sprint-54-research.md
printf '| T-900 | x | S | ⬜ Pendiente | — | x |\n' > docs/sprints/sprint-54.md
printf '#!/usr/bin/env bash\nexit 0\n' > tests/test-x.sh
printf '#!/usr/bin/env bash\nexit 0\n' > tests/validate-control-plane.sh
chmod +x tests/validate-control-plane.sh tests/test-x.sh
printf 'base\n' > cambio.txt
git add -A; git commit -qm base; BASE_SHA="$(git rev-parse HEAD)"
run_mc(){ MC_GH_MODE="${GHMODE:-SUCCESS}" MC_TEST_MODE=1 GH_BIN="$TMP/bin/gh" \
  bash "$R/scripts/agent/merge-conditional.sh" --task-id T-900 --pr 1 --base "$BASE_SHA" --json 2>/dev/null; }
cond(){ printf '%s' "$1" | python3 -c 'import json,sys
d=json.load(sys.stdin)
m={c["name"]:c["status"] for c in d["conditions"]}
print(m.get(sys.argv[1],"AUSENTE"))' "$2"; }
echo "== Fixture completo (CI verde, juez PASS con test en diff) -> PASS =="
git checkout -q -b feat/test "$BASE_SHA"
printf 'modificado\n' >> cambio.txt
printf '#!/usr/bin/env bash\nexit 0\n' >> tests/test-x.sh
chmod +x tests/test-x.sh
git add -A; git commit -qm complete
OUT="$(run_mc)"; RC=$?
[ "$(cond "$OUT" ci)" = PASS ] && [ "$(cond "$OUT" judge)" = PASS ] \
  && ok "ci+judge PASS (rc=$RC): $OUT" || ko "rc=$RC OUT=$OUT"

echo "== Sin test en diff -> behavior-test FAIL =="
git checkout -q "$BASE_SHA" -- tests/test-x.sh 2>/dev/null || true
git checkout -q -B feat/test2 "$BASE_SHA"; printf 'x\n' >> cambio.txt
git add -A; git commit -qm change --allow-empty
OUT="$(run_mc)"; [ "$(cond "$OUT" behavior-test)" = FAIL ] && ok "behavior-test FAIL nombrado" || ko "OUT=$OUT"

echo "== CI roja -> ci FAIL =="
GHMODE=FAILURE OUT="$(run_mc)" GHMODE=SUCCESS; [ "$(cond "$OUT" ci)" = FAIL ] && ok "ci FAIL" || ko "OUT=$OUT"

echo "== Sin gh (GH_BIN a ruta inexistente, sin MC_TEST_MODE) -> ci FAIL fail-closed =="
OUT="$(GH_BIN=/nonexistent/gh bash "$R/scripts/agent/merge-conditional.sh" --task-id T-900 --pr 1 --base "$BASE_SHA" --json 2>/dev/null)"
[ "$(cond "$OUT" ci)" = FAIL ] && ok "sin gh -> FAIL" || ko "OUT=$OUT"

echo "RESULT: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
