#!/usr/bin/env bash
# scripts/agent/merge-conditional.sh — Régimen Desatendido A en código (T-286)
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
    if [ "${MC_TEST_MODE:-}" != "1" ] && [ -n "${GH_BIN:-}" ] && [ -x "$GH_BIN" ]; then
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
# --- (1) CI verde via gh pr view --json statusCheckRollup ---
# Comprobar que PR existe, target main, headRefOid == HEAD local, y checks nominales
if command -v "$GH_BIN_RESOLVED" >/dev/null 2>&1 && [ -n "$PR_NUM" ]; then
  PR_JSON="$("$GH_BIN_RESOLVED" pr view "$PR_NUM" --json headRefOid,baseRefName,statusCheckRollup 2>/dev/null || true)"
  if [ -z "$PR_JSON" ] || [ "$PR_JSON" = "null" ]; then
    CI_OK=false; CI_REASON="gh pr view $PR_NUM sin salida (PR no existe o sin red)"
  else
    CI_OK=true; CI_REASON=""
    HEAD_REF_OID="$(printf '%s' "$PR_JSON" | python3 -c 'import json,sys
d=json.load(sys.stdin); print(d.get("headRefOid",""))' 2>/dev/null || echo "")"
    BASE_REF_NAME="$(printf '%s' "$PR_JSON" | python3 -c 'import json,sys
d=json.load(sys.stdin); print(d.get("baseRefName",""))' 2>/dev/null || echo "")"
    # Verificar target es main
    if [ "$BASE_REF_NAME" != "main" ]; then
      CI_OK=false; CI_REASON="PR baseRefName=$BASE_REF_NAME, se requiere main"
    fi
    # Verificar headRefOid == HEAD local
    LOCAL_HEAD="$(git -C "$REPO_ROOT" rev-parse HEAD 2>/dev/null || echo "")"
    if [ -z "$LOCAL_HEAD" ]; then
      CI_OK=false; CI_REASON="no se pudo obtener HEAD local del repo"
    elif [ -z "$HEAD_REF_OID" ]; then
      CI_OK=false; CI_REASON="PR sin headRefOid"
    elif [ "$HEAD_REF_OID" != "$LOCAL_HEAD" ]; then
      CI_OK=false; CI_REASON="headRefOid del PR ($HEAD_REF_OID) != HEAD local ($LOCAL_HEAD)"
    fi
    # Extraer checks nominales requeridos de statusCheckRollup
    CHECKS_JSON="$(printf '%s' "$PR_JSON" | python3 -c 'import json,sys
try:
    d=json.load(sys.stdin)
    rollup = d.get("statusCheckRollup", [])
    required = ["Suites (discovery)", "Control Plane", "Hygiene"]
    found = {}
    for r in rollup:
        name = r.get("name", "")
        if name in required:
            state = r.get("status") or r.get("state") or ""
            found[name] = {"state": state, "conclusion": r.get("conclusion", "")}
    import json
    print(json.dumps(found))
except Exception:
    print("{}")' 2>/dev/null || echo "{}")"
    # Verificar que todos los checks requeridos están presentes y COMPLETED/SUCCESS
    REQUIRED_CHECKS=("Suites (discovery)" "Control Plane" "Hygiene")
    ALL_CHECKS_OK=true
    CHECK_DETAILS=""
    for check_name in "${REQUIRED_CHECKS[@]}"; do
      CHECK_STATE="$(printf '%s' "$CHECKS_JSON" | python3 -c 'import json,sys
try:
    d=json.load(sys.stdin)
    print(d.get(sys.argv[1], {}).get("state", "AUSENTE"))
except Exception:
    print("AUSENTE")' "$check_name" 2>/dev/null || echo "AUSENTE")"
      CHECK_CONCLUSION="$(printf '%s' "$CHECKS_JSON" | python3 -c 'import json,sys
try:
    d=json.load(sys.stdin)
    print(d.get(sys.argv[1], {}).get("conclusion", "AUSENTE"))
except Exception:
    print("AUSENTE")' "$check_name" 2>/dev/null || echo "AUSENTE")"
      CHECK_DETAILS="$CHECK_DETAILS $check_name=$CHECK_STATE/$CHECK_CONCLUSION"
      if [ "$CHECK_STATE" != "COMPLETED" ] || [ "$CHECK_CONCLUSION" != "SUCCESS" ]; then
        ALL_CHECKS_OK=false
      fi
    done
    if [ "$ALL_CHECKS_OK" != true ]; then
      CI_OK=false; CI_REASON="checks requeridos no verdes:$CHECK_DETAILS"
    fi
  fi
  # add_cond CI exactamente UNA VEZ para preservar el índice 1:1 con NAMES
  if [ "$CI_OK" = true ]; then
    add_cond PASS "CI verde para PR $PR_NUM (base $BASE_REF_NAME, headRefOid==HEAD)$CHECK_DETAILS"
  else
    add_cond FAIL "CI no apto:$CI_REASON"
  fi
else
  add_cond FAIL "gh no disponible o --pr ausente (sin evidencia de CI)"
fi
# --- diff vs base (compartido 3-7) ---
DIFF_FILES="$(git -C "$REPO_ROOT" diff --name-only "$BASE_REF...HEAD" 2>/dev/null || true)"
DIFF_TEXT="$(git -C "$REPO_ROOT" diff "$BASE_REF...HEAD" 2>/dev/null || true)"
TASK_REL=".agents/tasks/task-${TASK_ID}.md"
git -C "$REPO_ROOT" cat-file -e "$BASE_REF:$TASK_REL" 2>/dev/null || TASK_REL=".agents/tasks/task-${TASK_ID#T-}.md"
# --- (2) Juez PASS y (5) Sin secretos mediante scripts extraídos de la base protegida ---
TMP_GATE_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_GATE_DIR"' EXIT

# Extraer verify-goal.sh de la base protegida
EXTRACTED_VG="$TMP_GATE_DIR/verify-goal.sh"
if git -C "$REPO_ROOT" show "$BASE_REF:scripts/agent/verify-goal.sh" > "$EXTRACTED_VG" 2>/dev/null && [ -s "$EXTRACTED_VG" ]; then
  chmod +x "$EXTRACTED_VG"
  if JUDGE_OUT="$(cd "$REPO_ROOT" && bash "$EXTRACTED_VG" --task-id "$TASK_ID" --base "$BASE_REF" --strict --json 2>/dev/null)"; then
    JUDGE_RC=0
  else
    JUDGE_RC=$?
  fi
else
  JUDGE_OUT=""
  JUDGE_RC=1
fi

JST="$(printf '%s' "$JUDGE_OUT" | jqget status)"
if [ $JUDGE_RC -eq 0 ] && [ "$JST" = "PASS" ]; then
  add_cond PASS "verify-goal extraído de $BASE_REF (--strict) PASS (exit 0, status PASS)"
else
  add_cond FAIL "verify-goal de $BASE_REF no superado (exit=$JUDGE_RC, status=${JST:-sin-salida})"
fi

# --- (3) Test del comportamiento en el diff ---
TEST_IN_DIFF="$(printf '%s\n' "$DIFF_FILES" | grep -E '^tests/' | head -1 || true)"
if [ -n "$TEST_IN_DIFF" ]; then
  RUNNER="$(printf '%s' "$JUDGE_OUT" | jqget tests_pass)"
  [ "$RUNNER" = "True" ] && add_cond PASS "test en diff: $TEST_IN_DIFF (juez tests_pass)" || add_cond FAIL "test en diff ($TEST_IN_DIFF) pero juez sin tests_pass"
else add_cond FAIL "sin fichero tests/ en el diff (test del comportamiento ausente)"; fi

# --- (4) Diff dentro de la caja (leída de la base) ---
if [ $JUDGE_RC -eq 0 ] && [ "$JST" = "PASS" ]; then
  add_cond PASS "allowlist_pass del juez sobre diff leído de $BASE_REF"
else
  add_cond FAIL "juez no PASS: caja no acreditada (allowlist_pass=$(printf '%s' "$JUDGE_OUT" | jqget allowlist_pass))"
fi

# --- (5) Sin secretos: security-scan extraído de la base protegida ---
EXTRACTED_SEC="$TMP_GATE_DIR/security-scan.sh"
if git -C "$REPO_ROOT" show "$BASE_REF:scripts/agent/security-scan.sh" > "$EXTRACTED_SEC" 2>/dev/null && [ -s "$EXTRACTED_SEC" ]; then
  chmod +x "$EXTRACTED_SEC"
  if SEC_RUN="$(cd "$REPO_ROOT" && bash "$EXTRACTED_SEC" --diff "$BASE_REF...HEAD" --json 2>/dev/null)"; then
    SEC_RC=0
  else
    SEC_RC=$?
  fi
  SEC_ST="$(printf '%s' "$SEC_RUN" | jqget status)"
  if [ $SEC_RC -eq 0 ] && [ "$SEC_ST" = "PASS" ]; then
    add_cond PASS "security-scan extraído de $BASE_REF sin bloqueantes"
  else
    add_cond FAIL "security-scan de $BASE_REF falló (exit=$SEC_RC, status=${SEC_ST:-?})"
  fi
else
  add_cond FAIL "security-scan.sh ausente en la base protegida $BASE_REF"
fi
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
  for i in "${!NAMES[@]}"; do echo "  [${STATUS[$i]}] ${NAMES[$i]}: ${EVIDENCE[$i]}" >&2; done
else
  echo "merge-conditional Tarea=$TASK_ID PR=${PR_NUM:-<ninguno>} -> $VERDICT"
  for i in "${!NAMES[@]}"; do echo "  [${STATUS[$i]}] ${NAMES[$i]}: ${EVIDENCE[$i]}"; done
fi
exit $EXIT