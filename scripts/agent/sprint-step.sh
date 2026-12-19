#!/usr/bin/env bash
# scripts/agent/sprint-step.sh — T-294: transiciones deterministas del sprint.
# El coordinador decide la transición y lee un JSON de una línea; la
# fontanería (git, gh, juez, registro) la ejecuta este script fail-closed.
# Cada transición valida rol y estado contra el ledger antes de ejecutar:
# si el coordinador implementó código o tocó registros/deliberación, aborta
# (chequeo de vacilaciones acordado 2026-12-17). Detalle a fichero de log.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
if [ -n "${SPRINT_LEDGER:-}" ]; then LEDGER="$SPRINT_LEDGER";
else LEDGER="$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null || echo "$ROOT/.git")/agent-os/sprint-ledger.jsonl";
  case "$LEDGER" in /*) ;; *) LEDGER="$ROOT/$LEDGER";; esac; fi
LOG_DIR="$ROOT/.agents/context/sprint-step-logs"
START_MS=$(python3 -c 'import time; print(int(time.time()*1000))')
STEP="unknown"; TASK=""; DELIB_HASH=""; LOG_FILE=""

guarded_bin() {
  local v="${1:-}" d="$2"
  [ -z "$v" ] && { echo "$d"; return; }
  if [ "${AGENT_OS_TEST_MODE:-}" = "1" ]; then echo "$v";
  else case "$v" in */tests/*) echo "$v";; *) echo "$d";; esac; fi
}
GH_BIN=$(guarded_bin "${GH_BIN:-}" "gh")
DISPATCH_BIN=$(guarded_bin "${SPRINT_STEP_DISPATCH_BIN:-}" "$SCRIPT_DIR/opencode-dispatch.sh")
WORKTREE_BIN=$(guarded_bin "${SPRINT_STEP_WORKTREE_BIN:-}" "$SCRIPT_DIR/worktree-dispatch.sh")
VERIFY_BIN=$(guarded_bin "${SPRINT_STEP_VERIFY_BIN:-}" "$SCRIPT_DIR/verify-goal.sh")
MERGE_COND_BIN=$(guarded_bin "${SPRINT_STEP_MERGE_COND_BIN:-}" "$SCRIPT_DIR/merge-conditional.sh")
CLOSE_BIN=$(guarded_bin "${SPRINT_STEP_CLOSE_BIN:-}" "$SCRIPT_DIR/close-task.sh")

emit() {
  local status="$1" frag="$2" rc="$3" now dur out
  now=$(python3 -c 'import time; print(int(time.time()*1000))'); dur=$((now-START_MS))
  out=$(printf '{"status":"%s","step":"%s","task":"%s","head":"%s","duration_ms":%s%s}' \
    "$status" "$STEP" "$TASK" "$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo none)" "$dur" "$frag")
  mkdir -p "$(dirname "$LEDGER")"
  printf '{"ts":"%s","step":"%s","task":"%s","result":"%s","head":"%s","duration_ms":%s,"output_bytes":%s,"deliberation_hash":"%s"}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$STEP" "$TASK" "$status" \
    "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo none)" "$dur" "${#out}" "$DELIB_HASH" >> "$LEDGER"
  printf '%s\n' "$out"; exit "$rc"
}
fail() { emit error ",\"detail\":\"$1\"" 1; }
# T-298: concurrencia se propaga en el JSON de una línea, no enterrada en el log.
fail_if_concurrency() {
  if [ -n "${LOG_FILE:-}" ] && grep -q 'CONCURRENCY_LIMIT_REACHED' "$LOG_FILE" 2>/dev/null; then
    emit error ",\"code\":\"CONCURRENCY_LIMIT_REACHED\",\"detail\":\"Límite de concurrencia alcanzado: parada y escalada al operador; sin subagente nativo ni implementación del coordinador (log: $LOG_FILE)\"" 29
  fi
}
ok() { emit ok "$1" 0; }

role_guard() {
  [ "${AGENT_OS_ROLE:-coordinator}" = "worker" ] && return 0
  local dirty bad
  dirty=$(git -C "$ROOT" status --porcelain 2>/dev/null || true)
  bad=$(printf '%s\n' "$dirty" | grep -E 'dispatched\.jsonl|bypass-ledger|deliberation-' || true)
  [ -n "$bad" ] && fail "guardia de rol: registros modificados fuera de transición"
  bad=$(printf '%s\n' "$dirty" | sed 's/^...//' | grep -E '^(scripts|tests|src|app)/' || true)
  [ -n "$bad" ] && fail "guardia de rol: código modificado por el coordinador fuera de worktree"
  return 0
}

deliberation_guard() {
  [ -n "$TASK" ] || return 0
  local f="$ROOT/.agents/context/deliberation-${TASK}.json"
  [ -f "$f" ] || return 0
  DELIB_HASH=$(sha256sum "$f" | awk '{print $1}')
  local prev
  prev=$(grep "\"task\":\"$TASK\"" "$LEDGER" 2>/dev/null | grep -o '"deliberation_hash":"[^"]*"' | grep -v '""' | tail -1 | cut -d'"' -f4 || true)
  if [ -n "$prev" ] && [ "$prev" != "$DELIB_HASH" ]; then
    fail "deliberación inmutable: hash cambió para $TASK"
  fi
}

run_logged() {
  local name="$1"; shift
  mkdir -p "$LOG_DIR"
  LOG_FILE="$LOG_DIR/${name}-$(date -u +%Y%m%dT%H%M%SZ)-$$.log"
  "$@" >"$LOG_FILE" 2>&1; return $?
}

model_auto() {
  python3 - "$ROOT" "${1:-code}" <<'PY'
import datetime, json, os, re, sys
root, tipo = sys.argv[1], sys.argv[2]
try:
    import yaml
except ImportError:
    print(json.dumps({"error":"PyYAML no disponible"})); sys.exit(1)
def load(p):
    with open(p) as f: return yaml.safe_load(f)
try:
    policy = load(os.path.join(root,".agents/config/routing-policy.yaml"))
    inv = load(os.path.join(root,".agents/config/model-inventory.yaml"))
    deny = load(os.path.join(root,".agents/config/model-denylist.yaml"))
except Exception as e:
    print(json.dumps({"error":f"config ilegible: {e}"})); sys.exit(1)
now = datetime.datetime.now()
def age_days(s):
    try: return (now-datetime.datetime.fromisoformat(str(s))).total_seconds()/86400
    except Exception: return 999
bench = policy.get("benchmarks") or {}
if age_days(bench.get("generated_at")) > 7:
    print(json.dumps({"error":"benchmark no fresco (>7d): parada a humano"})); sys.exit(1)
ranking = [r["model"] for r in (bench.get("task_types",{}).get(tipo,{}) or {}).get("ranking",[]) if r.get("ok")]
if not ranking:
    print(json.dumps({"error":f"sin ranking para tipo {tipo}"})); sys.exit(1)
denied = {e["id"] for e in (deny.get("excluded") or [])}
catalog = {}
for prov, data in (inv.get("providers") or {}).items():
    for m in (data or {}).get("models",[]) or []:
        catalog[f"{prov}/{m['id']}"] = m.get("probe") or {}
def canonical(mid):
    return re.sub(r"(:free|-free)$","",mid.split("/")[-1].lower())
def usable(mid):
    if mid in denied or "/auto" in mid: return False
    if canonical(mid) in {"free","blog","codigo","calidad","gratuito","auto"}: return False
    probe = catalog.get(mid)
    if not probe or probe.get("status") != "tool_ok": return False
    if age_days(probe.get("date")) > 7: return False
    rl = probe.get("rate_limit") or {}
    retry = rl.get("retry-after") if isinstance(rl,dict) else None
    if retry:
        try:
            if float(retry) > 0 and age_days(probe.get("date"))*86400 < float(retry): return False
        except Exception: pass
    return True
ladder, seen = [], set()
for mid in ranking:
    if not usable(mid): continue
    canon = canonical(mid)
    if canon in seen: continue
    seen.add(canon)
    providers = [c for c in catalog if canonical(c)==canon and usable(c)]
    providers.sort(key=lambda c:(c!=mid,c))
    ladder.extend(providers)
if not ladder:
    # Fallback: ranking agotado (combos/denylist) -> inventario tool_ok fresco.
    ladder = sorted([c for c in catalog if usable(c)])
if not ladder:
    print(json.dumps({"error":"sin modelo concreto tool_ok fresco fuera de denylist"})); sys.exit(1)
# Producción: anotaciones de roles sobre trabajo real (documento separado
# del benchmark de probe). >=2 notas: media<=2 demueve, media>=4 promueve.
prod_path = os.path.join(root,".agents/config/model-production.yaml")
scores = {}
try:
    prod = load(prod_path) or {}
    for e in prod.get("entries") or []:
        if e.get("type") in (tipo, None):
            scores.setdefault(e.get("model"), []).append(float(e.get("score")))
except Exception:
    scores = {}
def tier(mid):
    vals = scores.get(mid) or []
    if len(vals) < 2: return 1
    avg = sum(vals)/len(vals)
    return 0 if avg >= 4 else (2 if avg <= 2 else 1)
ladder = sorted(ladder, key=tier)
evidence = {m: {"notes": len(v), "avg": round(sum(v)/len(v),2)}
            for m, v in scores.items() if m in ladder}
print(json.dumps({"model":ladder[0],"ladder":ladder,"type":tipo,
                  "production":evidence}))
PY
}

wait_ci() {
  local pr="$1" timeout_s="${2:-900}" poll_s="${3:-15}" waited=0 out state
  while :; do
    out=$("$GH_BIN" pr view "$pr" --json statusCheckRollup 2>/dev/null) || return 1
    state=$(printf '%s' "$out" | python3 -c '
import json,sys
try: checks=json.load(sys.stdin).get("statusCheckRollup") or []
except Exception: print("FAIL"); raise SystemExit
if not checks: print("PENDING"); raise SystemExit
states=[(c.get("status"),c.get("conclusion")) for c in checks]
if any(s!="COMPLETED" for s,_ in states): print("PENDING")
elif all(c=="SUCCESS" for _,c in states): print("PASS")
else: print("FAIL")')
    [ "$state" = "PASS" ] && return 0
    [ "$state" = "FAIL" ] && return 1
    [ "$waited" -ge "$timeout_s" ] && return 2
    sleep "$poll_s"; waited=$((waited+poll_s))
  done
}

evaluate() {
  role_guard; deliberation_guard
  local pr="" wait=false base="origin/main"
  while [ $# -gt 0 ]; do case "$1" in
    --pr) pr="$2"; shift 2;; --wait-ci) wait=true; shift;;
    --base) base="$2"; shift 2;; *) fail "argumento desconocido: $1";;
  esac; done
  if [ "$wait" = true ]; then
    [ -n "$pr" ] || fail "evaluate --wait-ci exige --pr"
    wait_ci "$pr" "${SPRINT_STEP_CI_TIMEOUT:-900}" "${SPRINT_STEP_CI_POLL:-15}"
    case $? in 0) ;; 2) emit pending ',"detail":"CI pendiente"' 2;; *) fail "CI en rojo en PR $pr";; esac
  fi
  local head tree receipt_dir receipt
  head=$(git -C "$ROOT" rev-parse HEAD); tree=$(git -C "$ROOT" rev-parse 'HEAD^{tree}')
  receipt_dir="$ROOT/.agents/context/receipts"; mkdir -p "$receipt_dir"
  receipt="$receipt_dir/${TASK}-${head}.json"
  if [ -f "$receipt" ] && grep -q '"rc":0' "$receipt" && grep -q "\"tree_sha\":\"$tree\"" "$receipt"; then
    ok ",\"detail\":\"recibo por SHA reutilizado\",\"receipt\":{\"head_sha\":\"$head\",\"tree_sha\":\"$tree\",\"base\":\"$base\",\"rc\":0}"
  fi
  if run_logged "evaluate-$TASK" bash "$VERIFY_BIN" --task-id "$TASK" --base "$base" --strict --json; then
    printf '{"head_sha":"%s","tree_sha":"%s","base":"%s","rc":0}\n' "$head" "$tree" "$base" > "$receipt"
    ok ",\"detail\":\"juez PASS\",\"log\":\"$LOG_FILE\",\"receipt\":{\"head_sha\":\"$head\",\"tree_sha\":\"$tree\",\"base\":\"$base\",\"rc\":0}"
  else
    printf '{"head_sha":"%s","tree_sha":"%s","base":"%s","rc":1}\n' "$head" "$tree" "$base" > "$receipt"
    fail "juez FAIL (log: $LOG_FILE)"
  fi
}

dispatch() {
  role_guard; deliberation_guard
  local instruction="" model="auto" tipo="code" timeout_s="1200"
  while [ $# -gt 0 ]; do case "$1" in
    --instruction) instruction="$2"; shift 2;;
    --model) model="$2"; shift 2;;
    --type) tipo="$2"; shift 2;;
    --timeout) timeout_s="$2"; shift 2;;
    *) fail "argumento desconocido: $1";;
  esac; done
  [ -n "$instruction" ] || fail "dispatch exige --instruction"
  if [ "$model" = "auto" ]; then
    local resolved
    resolved=$(model_auto "$tipo") || fail "model-auto sin candidato"
    model=$(printf '%s' "$resolved" | python3 -c 'import json,sys; print(json.load(sys.stdin)["model"])')
  fi
  case "$model" in */auto|*/auto:*|*combo*) fail "modelo concreto obligatorio, router rechazado: $model";; esac
  local registry="$ROOT/.agents/context/dispatched.jsonl" wt="" branch=""
  if [ -f "$registry" ]; then
    read -r wt branch <<EOF
$(python3 - "$registry" "$TASK" <<'PY'
import json,sys
wt=branch=""
for line in open(sys.argv[1]):
    try: e=json.loads(line)
    except Exception: continue
    if e.get("task_id")==sys.argv[2]:
        wt,branch=e.get("worktree_path",""),e.get("branch","")
print(wt,branch)
PY
)
EOF
  fi
  if [ -n "$wt" ] && [ ! -d "$wt" ] && [ -n "$branch" ] && git -C "$ROOT" rev-parse --verify "$branch" >/dev/null 2>&1; then
    git -C "$ROOT" worktree add "$wt" "$branch" >/dev/null 2>&1 || fail "no se pudo recrear worktree registrado"
  fi
  if [ -z "$wt" ] || [ ! -d "$wt" ]; then
    if ! run_logged "worktree-$TASK" bash "$WORKTREE_BIN" --task-id "$TASK" --profile coder --json; then
      fail_if_concurrency
      fail "worktree-dispatch falló (log: $LOG_FILE)"
    fi
    wt=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("worktree_path",""))' "$LOG_FILE" 2>/dev/null || true)
    [ -n "$wt" ] || fail "worktree-dispatch sin worktree_path"
  fi
  if run_logged "dispatch-$TASK" bash "$DISPATCH_BIN" --task-id "$TASK" --model "$model" \
       --instruction "$instruction" --worktree "$wt" --timeout "$timeout_s" --json; then
    ok ",\"detail\":\"despachado\",\"model\":\"$model\",\"worktree\":\"$wt\",\"log\":\"$LOG_FILE\""
  else
    fail_if_concurrency
    fail "opencode-dispatch falló (log: $LOG_FILE)"
  fi
}

close_task() {
  role_guard; deliberation_guard
  local override=""
  while [ $# -gt 0 ]; do case "$1" in
    --override-reason) override="$2"; shift 2;;
    *) fail "argumento desconocido: $1";;
  esac; done
  local args=("$TASK")
  [ -n "$override" ] && args+=(--override-reason "$override")
  run_logged "close-$TASK" bash "$CLOSE_BIN" "${args[@]}" || fail "close-task falló (log: $LOG_FILE)"
  local dirty
  dirty=$(git -C "$ROOT" status --porcelain)
  if [ "$dirty" = " M .agents/context/bypass-ledger.jsonl" ]; then
    git -C "$ROOT" add -- .agents/context/bypass-ledger.jsonl
    git -C "$ROOT" commit -q -m "chore(bypass): registra override de cierre $TASK en el ledger ($TASK)" \
      || fail "commit del ledger falló"
  elif [ -n "$dirty" ]; then
    fail "cierre con árbol sucio"
  fi
  ok ",\"detail\":\"cerrada\",\"log\":\"$LOG_FILE\""
}

merge_close() {
  role_guard; deliberation_guard
  local pr="" next="" instruction="" override=""
  while [ $# -gt 0 ]; do case "$1" in
    --pr) pr="$2"; shift 2;; --next) next="$2"; shift 2;;
    --instruction) instruction="$2"; shift 2;;
    --override-reason) override="$2"; shift 2;;
    *) fail "argumento desconocido: $1";;
  esac; done
  [ -n "$pr" ] || fail "merge-close exige --pr"
  wait_ci "$pr" "${SPRINT_STEP_CI_TIMEOUT:-900}" "${SPRINT_STEP_CI_POLL:-15}"
  case $? in 0) ;; 2) emit pending ',"detail":"CI pendiente"' 2;; *) fail "CI en rojo en PR $pr";; esac
  run_logged "merge-conditional-$TASK" bash "$MERGE_COND_BIN" --task-id "$TASK" --pr "$pr" --json \
    || fail "merge-conditional FAIL (log: $LOG_FILE)"
  run_logged "merge-$TASK" "$GH_BIN" pr merge "$pr" --merge || fail "gh pr merge falló (log: $LOG_FILE)"
  git -C "$ROOT" fetch origin >/dev/null 2>&1 || true
  if [ "$(git -C "$ROOT" branch --show-current)" = "main" ]; then
    git -C "$ROOT" merge --ff-only origin/main >/dev/null 2>&1 || fail "main local no avanza ff-only"
  fi
  local close_args=()
  [ -n "$override" ] && close_args+=(--override-reason "$override")
  ( close_task "${close_args[@]}" ) >/dev/null || fail "cierre tras merge falló"
  if [ -n "$next" ]; then
    [ -n "$instruction" ] || fail "merge-close --next exige --instruction"
    TASK="$next"
    ( dispatch --instruction "$instruction" ) >/dev/null || fail "despacho de la siguiente tarea falló"
  fi
  ok ",\"detail\":\"mergeado y cerrado\",\"pr\":$pr"
}

amplify_box() {
  role_guard
  [ $# -ge 1 ] || fail "amplify-box exige al menos un archivo"
  local files=("$@") orig_branch task_file=".agents/tasks/task-${TASK#T-}.md"
  orig_branch=$(git -C "$ROOT" branch --show-current)
  [ -z "$(git -C "$ROOT" status --porcelain)" ] || fail "amplify-box exige árbol limpio"
  git -C "$ROOT" fetch origin >/dev/null 2>&1 || fail "fetch falló"
  local branch="chore/amplify-${TASK}-$(date -u +%Y%m%dT%H%M%S)" wt
  wt=$(mktemp -d)
  git -C "$ROOT" worktree add -b "$branch" "$wt" origin/main >/dev/null 2>&1 \
    || fail "no se pudo crear worktree de ampliación"
  python3 - "$wt/$task_file" "${files[@]}" <<'PY' || fail "no se pudo editar la caja en base"
import sys
path, files = sys.argv[1], sys.argv[2:]
text = open(path).read()
for f in files:
    if f not in text:
        marker = "## Caja de archivos\n"
        if marker not in text: sys.exit(1)
        text = text.replace(marker, marker + f"- {f}\n", 1)
open(path,"w").write(text)
PY
  git -C "$wt" add -- "$task_file"
  git -C "$wt" commit -q -m "chore($TASK): ampliar caja de archivos" || fail "commit de ampliación falló"
  git -C "$wt" push -q origin "$branch" || fail "push de ampliación falló"
  local pr_url pr
  pr_url=$("$GH_BIN" pr create --head "$branch" --base main \
    --title "chore($TASK): ampliar caja de archivos" \
    --body "Ampliación de caja en base vía sprint-step amplify-box." 2>/dev/null) \
    || fail "gh pr create falló"
  pr=$(printf '%s' "$pr_url" | grep -oE '[0-9]+$' || true)
  [ -n "$pr" ] || fail "PR de ampliación sin número"
  wait_ci "$pr" "${SPRINT_STEP_CI_TIMEOUT:-900}" "${SPRINT_STEP_CI_POLL:-15}"
  case $? in 0) ;; 2) emit pending ",\"detail\":\"CI pendiente en PR $pr\"" 2;; *) fail "CI en rojo en PR $pr";; esac
  "$GH_BIN" pr merge "$pr" --merge >/dev/null 2>&1 || fail "merge de ampliación falló"
  git -C "$ROOT" worktree remove --force "$wt" >/dev/null 2>&1 || true
  git -C "$ROOT" fetch origin >/dev/null 2>&1 || fail "fetch tras merge falló"
  if [ "$orig_branch" = "main" ]; then
    git -C "$ROOT" merge --ff-only origin/main >/dev/null 2>&1 || fail "main no avanza ff-only"
  else
    git -C "$ROOT" rebase origin/main >/dev/null 2>&1 || fail "rebase sobre origin/main falló"
  fi
  ok ",\"detail\":\"caja ampliada en base\",\"pr\":$pr"
}

digest() {
  python3 - "$ROOT" <<'PY'
import json, os, subprocess, sys
root = sys.argv[1]
def headings(path, limit=25):
    try: lines = open(path).read().splitlines()
    except Exception: return []
    return [l.strip() for l in lines if l.startswith("#")][:limit]
def git(*a):
    return subprocess.run(["git","-C",root,*a],capture_output=True,text=True).stdout.strip()
pending = []
sprints = os.path.join(root,"docs/sprints")
if os.path.isdir(sprints):
    for name in sorted(os.listdir(sprints)):
        if name.startswith("sprint-") and name.endswith(".md") and "research" not in name:
            for line in open(os.path.join(sprints,name)):
                if "⬜" in line and "T-" in line: pending.append(line.strip()[:160])
print(json.dumps({"status":"ok","step":"digest","branch":git("branch","--show-current"),
  "head":git("rev-parse","--short","HEAD"),"dirty":bool(git("status","--porcelain")),
  "agents_headings":headings(os.path.join(root,"AGENTS.md")),
  "orchestrator_headings":headings(os.path.join(root,".agents/skills/orchestrator/SKILL.md")),
  "pending_tasks":pending[:20]}, ensure_ascii=False))
PY
}

report() {
  python3 - "$ROOT" "$LEDGER" <<'PY'
import collections, json, os, sys
root, ledger = sys.argv[1], sys.argv[2]
steps, results, total_ms = collections.Counter(), collections.Counter(), 0
if os.path.isfile(ledger):
    for line in open(ledger):
        try: e = json.loads(line)
        except Exception: continue
        steps[e.get("step","?")] += 1
        results[e.get("result","?")] += 1
        total_ms += int(e.get("duration_ms") or 0)
def count_lines(p):
    try: return sum(1 for _ in open(p))
    except Exception: return 0
print(json.dumps({"status":"ok","step":"report","transitions":dict(steps),
  "results":dict(results),"total_duration_ms":total_ms,
  "dispatches":count_lines(os.path.join(root,".agents/context/dispatched.jsonl")),
  "bypasses":count_lines(os.path.join(root,".agents/context/bypass-ledger.jsonl"))},
  ensure_ascii=False))
PY
}

annotate_model() {
  local model="" role="" task="" tipo="code" score="" outcome="" note=""
  while [ $# -gt 0 ]; do case "$1" in
    --model) model="$2"; shift 2;; --role) role="$2"; shift 2;;
    --task) task="$2"; shift 2;; --type) tipo="$2"; shift 2;;
    --score) score="$2"; shift 2;; --outcome) outcome="$2"; shift 2;;
    --note) note="$2"; shift 2;;
    *) fail "argumento desconocido: $1";;
  esac; done
  TASK="$task"
  [ -n "$model" ] && [ -n "$role" ] && [ -n "$task" ] && [ -n "$note" ] \
    || fail "annotate-model exige --model --role --task --note"
  case "$score" in 1|2|3|4|5) ;; *) fail "score debe ser 1-5";; esac
  case "$outcome" in ok|parcial|fallo) ;; *) fail "outcome debe ser ok|parcial|fallo";; esac
  case "$tipo" in code|docs|tests|review) ;; *) fail "type debe ser code|docs|tests|review";; esac
  python3 - "$ROOT" "$model" "$role" "$task" "$tipo" "$score" "$outcome" "$note" <<'PYEOF' \
    || fail "no se pudo escribir la anotación"
import datetime, os, sys, yaml
root, model, role, task, tipo, score, outcome, note = sys.argv[1:9]
path = os.path.join(root, ".agents/config/model-production.yaml")
header = ""
data = {"version": "1.0.0", "entries": []}
if os.path.isfile(path):
    raw = open(path).read()
    header = "".join(l for l in raw.splitlines(True) if l.startswith("#"))
    data = yaml.safe_load(raw) or data
data.setdefault("entries", []).append({
    "date": datetime.datetime.now().strftime("%Y-%m-%dT%H:%M:%S"),
    "model": model, "role": role, "task": task, "type": tipo,
    "score": int(score), "outcome": outcome, "source": "production",
    "note": note})
with open(path, "w") as f:
    f.write(header)
    yaml.safe_dump(data, f, allow_unicode=True, sort_keys=False)
PYEOF
  ok ",\"detail\":\"anotación de producción registrada\",\"model\":\"$model\",\"score\":$score"
}

production_report() {
  python3 - "$ROOT" <<'PYEOF'
import collections, json, os, sys, yaml
root = sys.argv[1]
def load(p):
    try:
        with open(p) as f: return yaml.safe_load(f) or {}
    except Exception: return {}
bench = (load(os.path.join(root,".agents/config/routing-policy.yaml"))
         .get("benchmarks") or {}).get("task_types") or {}
prod = load(os.path.join(root,".agents/config/model-production.yaml"))
agg = collections.defaultdict(list)
for e in prod.get("entries") or []:
    agg[(e.get("model"), e.get("type"))].append(e)
rows = []
for (model, tipo), entries in sorted(agg.items()):
    ranking = [r["model"] for r in (bench.get(tipo) or {}).get("ranking", [])]
    rows.append({
        "model": model, "type": tipo,
        "benchmark_rank": ranking.index(model)+1 if model in ranking else None,
        "production_notes": len(entries),
        "production_avg": round(sum(e["score"] for e in entries)/len(entries), 2),
        "outcomes": dict(collections.Counter(e["outcome"] for e in entries)),
        "tasks": [e["task"] for e in entries]})
print(json.dumps({"status":"ok","step":"production-report","models":rows},
                 ensure_ascii=False))
PYEOF
}

QUIET=false
ARGS=()
for a in "$@"; do case "$a" in --json) ;; --quiet) QUIET=true;; *) ARGS+=("$a");; esac; done
set -- "${ARGS[@]:-}"
STEP="${1:-}"; [ $# -gt 0 ] && shift
sprint_report() {
  python3 - "$ROOT" "${1:-}" <<'PYEOF'
import glob, json, os, re, sys
root, sprint = sys.argv[1], sys.argv[2]
def read_jsonl(path):
    rows=[]
    if os.path.isfile(path):
        for line in open(path, errors="ignore"):
            try: rows.append(json.loads(line))
            except Exception: continue
    return rows
ledger=read_jsonl(os.path.join(root,".agents/context/sprint-ledger.jsonl"))
bypass=read_jsonl(os.path.join(root,".agents/context/bypass-ledger.jsonl"))
dispatched=read_jsonl(os.path.join(root,".agents/context/dispatched.jsonl"))
tasks=[]
for path in sorted(glob.glob(os.path.join(root,"docs/sprints/sprint-*.md"))+glob.glob(os.path.join(root,"docs/sprints/_archived/sprint-*.md"))):
    if sprint and sprint not in path: continue
    if "research" in path: continue
    for line in open(path, errors="ignore"):
        m=re.match(r"\|\s*(T-[\w]+)\s*\|([^|]*)\|[^|]*\|\s*([^|]*)\|", line)
        if m: tasks.append({"id":m.group(1),"title":m.group(2).strip(),"done":"✅" in m.group(3)})
lines=[f"# Acta de sprint {sprint or 'actual'}", "",
       f"Tareas: {sum(t['done'] for t in tasks)}/{len(tasks)} completadas", ""]
for t in tasks: lines.append(f"- {'✅' if t['done'] else '⬜'} {t['id']} {t['title']}")
lines += ["", f"Transiciones registradas: {len(ledger)}",
          f"Despachos: {len(dispatched)}",
          f"Overrides registrados: {len(bypass)}"]
for b in bypass[-20:]:
    lines.append(f"- override {b.get('task_id','')} {b.get('source','')}: {b.get('reason','')}")
blocked=[e for e in ledger if e.get("result") in ("error","pending")]
lines += ["", f"Bloqueos/errores en ledger: {len(blocked)}"]
print("\n".join(lines))
PYEOF
}

case "$STEP" in
  model-auto)
    tipo="${1:-code}"; [ "$tipo" = "--type" ] && tipo="${2:-code}"; out=$(model_auto "$tipo") || fail "model-auto sin candidato"
    if [ "$QUIET" = true ]; then
      model=$(printf '%s' "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin)["model"])')
      ok ",\"model\":\"$model\""
    fi
    ok ",\"detail\":$out" ;;
  evaluate|dispatch|close|merge-close|amplify-box)
    TASK="${1:-}"; [ -n "$TASK" ] || fail "falta task-id"; shift
    case "$STEP" in
      evaluate) evaluate "$@" ;;
      dispatch) dispatch "$@" ;;
      close) close_task "$@" ;;
      merge-close) merge_close "$@" ;;
      amplify-box) amplify_box "$@" ;;
    esac ;;
  digest) digest ;;
  report) report ;;
  sprint-report) sprint_report "${1:-}" ;;
  annotate-model) annotate_model "$@" ;;
  production-report) production_report ;;
  *) echo "Uso: sprint-step.sh {model-auto [tipo]|dispatch T-XXX --instruction txt|evaluate T-XXX [--pr N --wait-ci]|close T-XXX|merge-close T-XXX --pr N|amplify-box T-XXX archivo...|digest|report}" >&2; exit 64 ;;
esac
