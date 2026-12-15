#!/usr/bin/env bash
# scripts/agent/merge-conditional.sh — Régimen Desatendido A en código (T-282)
# Verifica las 7 condiciones de §11.1 (skill orchestrator). PASS solo con
# evidencia comprobable de TODAS; cualquier ausencia = FAIL fail-closed
# nombrando la condición. Determinista, $0 tokens de inferencia.
#
# Uso: merge-conditional.sh --task-id T-XXX [--pr N] [--base REF] [--json]
# Seams de test: GH_BIN (stub gh), MC_TEST_MODE=1 permite GH_BIN fuera de
# tests/; sin MC_TEST_MODE el binario se ignora salvo ruta bajo tests/.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
TASK_ID="" PR_NUM="" BASE_REF="origin/main" JSON=false
while [ $# -gt 0 ]; do case "$1" in
  --task-id) TASK_ID="$2"; shift 2;;
  --pr) PR_NUM="$2"; shift 2;;
  --base) BASE_REF="$2"; shift 2;;
  --json) JSON=true; shift;;
  -h|--help) sed -n '2,12p' "$0"; exit 0;;
  *) echo "ERROR: flag desconocido: $1" >&2; exit 2;;
esac; done
[ -n "$TASK_ID" ] || { echo "ERROR: --task-id obligatorio" >&2; exit 2; }
GH_BIN_RESOLVED="${GH_BIN:-gh}"
case "$GH_BIN_RESOLVED" in
  */tests/*|tests/*) ;;
  *)
    if [ "${MC_TEST_MODE:-}" != "1" ] && [ -n "${GH_BIN:-}" ]; then
      echo "[guard] GH_BIN ignorado fuera de tests (sin MC_TEST_MODE=1); usando gh del sistema" >&2
      GH_BIN_RESOLVED="gh"
    fi;;
esac
declare -a NAMES=(ci judge behavior-test box secrets no-sends no-real-contacts)
declare -a STATUS=() EVIDENCE=()
add_cond(){ STATUS+=("$1"); EVIDENCE+=("$2"); }
# shellcheck disable=SC1003
jqget(){ python3 -c 'import json,sys
try:
    d=json.load(sys.stdin); print(d.get(sys.argv[1],""))
except Exception: print("")' "$1"; }
# --- (1) CI verde via gh pr checks ---
if command -v "$GH_BIN_RESOLVED" >/dev/null 2>&1 && [ -n "$PR_NUM" ]; then
  CHK="$("$GH_BIN_RESOLVED" pr checks "$PR_NUM" --json name,state,conclusion 2>/dev/null || true)"
  if [ -z "$CHK" ]; then add_cond FAIL "gh pr checks $PR_NUM sin salida (sin checks o sin red)"
  else CHK_CMDS="$(printf '%s' "$CHK" | python3 -c 'import json,sys
rows=json.load(sys.stdin)
print(" ".join(f"{r.get(\"name\",\"?\")}={r.get(\"state\",\"?\")}/{r.get(\"conclusion\") or \"\"}" for r in rows))' 2>/dev/null || echo parse-error)"
    if printf '%s' "$CHK" | python3 -c 'import json,sys
rows=json.load(sys.stdin)
ok = bool(rows) and all(r.get("state")=="COMPLETED" and r.get("conclusion")=="SUCCESS" for r in rows)
sys.exit(0 if ok else 1)' 2>/dev/null; then add_cond PASS "checks: $CHK_CMDS"
    else add_cond FAIL "checks no verdes: $CHK_CMDS"; fi; fi
else add_cond FAIL "gh no disponible o --pr ausente (sin evidencia de CI)"; fi
# --- diff vs base (compartido 3-7) ---
DIFF_FILES="$(git -C "$REPO_ROOT" diff --name-only "$BASE_REF...HEAD" 2>/dev/null || true)"
DIFF_TEXT="$(git -C "$REPO_ROOT" diff "$BASE_REF...HEAD" 2>/dev/null || true)"
TASK_REL=".agents/tasks/task-${TASK_ID}.md"
git -C "$REPO_ROOT" cat-file -e "$BASE_REF:$TASK_REL" 2>/dev/null || TASK_REL=".agents/tasks/task-${TASK_ID#T-}.md"
# --- (2) Juez PASS ---
JUDGE_OUT="$(cd "$REPO_ROOT" && bash scripts/agent/verify-goal.sh --task-id "$TASK_ID" --base "$BASE_REF" --strict --json 2>/dev/null || true)"
JST="$(printf '%s' "$JUDGE_OUT" | jqget status)"
[ "$JST" = "PASS" ] && add_cond PASS "verify-goal --strict PASS" || add_cond FAIL "verify-goal status=${JST:-sin-salida}"
# --- (3) Test del comportamiento en el diff ---
TEST_IN_DIFF="$(printf '%s\n' "$DIFF_FILES" | grep -E '^tests/' | head -1 || true)"
if [ -n "$TEST_IN_DIFF" ]; then
  RUNNER="$(printf '%s' "$JUDGE_OUT" | jqget tests_pass)"
  [ "$RUNNER" = "True" ] && add_cond PASS "test en diff: $TEST_IN_DIFF (juez tests_pass)" || add_cond FAIL "test en diff ($TEST_IN_DIFF) pero juez sin tests_pass"
else add_cond FAIL "sin fichero tests/ en el diff (test del comportamiento ausente)"; fi
# --- (4) Diff dentro de la caja (leída de la base) ---
if [ "$JST" = "PASS" ]; then add_cond PASS "allowlist_pass del juez sobre diff leído de $BASE_REF"
else add_cond FAIL "juez no PASS: caja no acreditada (allowlist_pass=$(printf '%s' "$JUDGE_OUT" | jqget allowlist_pass))"; fi
# --- (5) Sin secretos: security-scan sin bloqueantes ---
SEC_BIN="$REPO_ROOT/scripts/agent/security-scan.sh"
if [ -x "$SEC_BIN" ] || [ -f "$SEC_BIN" ]; then
  SEC_OUT="$(cd "$REPO_ROOT" && bash "$SEC_BIN" --help >/dev/null 2>&1; echo probe-ok)"
  SEC_RUN="$(cd "$REPO_ROOT" && MC_SCAN_DIFF=1 bash "$SEC_BIN" --diff "$BASE_REF...HEAD" --json 2>/dev/null || true)"
  if [ -n "$SEC_RUN" ]; then
    SEC_ST="$(printf '%s' "$SEC_RUN" | jqget status)"
    [ "$SEC_ST" = "PASS" ] && add_cond PASS "security-scan sin bloqueantes" || add_cond FAIL "security-scan status=${SEC_ST:-?}: $(printf '%s' "$SEC_RUN" | jqget violations | head -c 200)"
  else
    # Fallback al contrato real del escáner: exit code sobre el árbol.
    (cd "$REPO_ROOT" && bash "$SEC_BIN" >/dev/null 2>&1); SEC_RC=$?
    [ $SEC_RC -eq 0 ] && add_cond PASS "security-scan exit 0 (sin modo diff)" || add_cond FAIL "security-scan exit $SEC_RC"
  fi
else add_cond FAIL "security-scan.sh no encontrado"; fi
# --- (6) Sin envíos: heurística declarada de comandos con efecto externo ---
SEND_HITS="$(printf '%s' "$DIFF_TEXT" | grep -nE '^\+[^+].*\b(sendmail|msmtp|mailx|\bmail\b[^a-z]|curl[^|]*(--data|-d|-F|--form)|wget[^|]*(--post-data|--body)|gh\s+(pr\s+)?(comment|review|release\s+create)|gh\s+api[^|]*(-X\s+POST|-f|--input)|twitter|telegram|slack\s+api|whatsapp|twilio|sendgrid|ses:|resend\.com|api\.telegram\.org)' | head -3 || true)"
[ -z "$SEND_HITS" ] && add_cond PASS "sin patrones de envío en el diff añadido" || add_cond FAIL "posible envío en diff: $(printf '%s' "$SEND_HITS" | head -1)"
# --- (7) Sin contactos reales: heurística declarada (emails/dominios nuevos) ---
CONTACT_ALLOW="$(git -C "$REPO_ROOT" show "$BASE_REF:$TASK_REL" 2>/dev/null | grep -oE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' | sort -u || true)"
ADDED_EMAILS="$(printf '%s' "$DIFF_TEXT" | grep -E '^\+[^+]' | grep -oE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' | sort -u || true)"
NEW_EMAILS=""
for e in $ADDED_EMAILS; do
  case "$e" in *@example.*|*@example.com|*@test.*|*@localhost|*@*.invalid|*@*.local) continue;; esac
  printf '%s\n' "$CONTACT_ALLOW" | grep -qxF "$e" && continue
  NEW_EMAILS="$NEW_EMAILS $e"
done
if [ -z "$(echo "$NEW_EMAILS" | tr -d ' ')" ]; then add_cond PASS "sin emails nuevos fuera de allowlist/ejemplo"
else add_cond FAIL "emails nuevos no allowlisted:$NEW_EMAILS"; fi
# --- veredicto ---
ALL_PASS=true; for s in "${STATUS[@]}"; do [ "$s" = "PASS" ] || ALL_PASS=false; done
if [ "$ALL_PASS" = true ]; then VERDICT=PASS; EXIT=0; else VERDICT=FAIL; EXIT=1; fi
if [ "$JSON" = true ]; then
  python3 - "$TASK_ID" "$PR_NUM" "$VERDICT" "${STATUS[*]}" "${EVIDENCE[*]}" <<'PYEOF'
import json, sys
names=["ci","judge","behavior-test","box","secrets","no-sends","no-real-contacts"]
status=sys.argv[4].split(); ev=sys.argv[5].split("\x1f") if "\x1f" in sys.argv[5] else None
conds=[{"name":n,"status":s} for n,s in zip(names,status)]
print(json.dumps({"task_id":sys.argv[1],"pr":sys.argv[2] or None,"status":sys.argv[3],"conditions":conds}))
PYEOF
  # evidencia textual separa (evitar quoting frágil en JSON principal)
  for i in "${!NAMES[@]}"; do echo "  [${STATUS[$i]}] ${NAMES[$i]}: ${EVIDENCE[$i]}" >&2; done
else
  echo "merge-conditional Tarea=$TASK_ID PR=${PR_NUM:-<ninguno>} -> $VERDICT"
  for i in "${!NAMES[@]}"; do echo "  [${STATUS[$i]}] ${NAMES[$i]}: ${EVIDENCE[$i]}"; done
fi
exit $EXIT
