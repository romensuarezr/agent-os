#!/usr/bin/env bash
# check-sprint.sh — Contexto determinista para /sprint-planning
# Uso: bash scripts/agent/check-sprint.sh
# Devuelve: ruta ROADMAP, estado sprint anterior, spillover, inbox, git log, system check.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
JSON_MODE=false

for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "check-sprint.sh" \
      "bash scripts/agent/check-sprint.sh" \
      "Recopila el contexto determinista para la planificación del sprint: roadmap, tareas activas, spillover, ideas y git log reciente." \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/check-sprint.sh" \
      "--json                   Emite salida en formato JSON (para --check-task)" \
      "--check-task <T-XXX>     Verifica el estado de una tarea dentro del sprint (alias de --check-task --task-id T-XXX)" \
      "--task-id <T-XXX>        ID de la tarea a consultar (requiere --check-task)"
  fi
done

# New: --check-task mode
CHECK_TASK=false
TASK_ID_CHECK=""

ORIGINAL_ARGS=("$@")
# Parse --check-task and --task-id for check mode
while [[ $# -gt 0 ]]; do
  case "$1" in
    --check-task)
      CHECK_TASK=true
      shift
      ;;
    --task-id)
      TASK_ID_CHECK="$2"
      shift 2
      ;;
    --json)
      JSON_MODE=true
      shift
      ;;
    *)
      shift
      ;;
  esac
done

# If --check-task is used without --task-id, it could be passed as positional argument
if [ "$CHECK_TASK" = true ] && [ -z "$TASK_ID_CHECK" ]; then
  # Check if the next arg is a task ID
  if [[ "$1" =~ ^T-[0-9]+$ ]]; then
    TASK_ID_CHECK="$1"
    shift
  fi
fi

for cmd in git grep head tail wc; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "❌ Error: Dependencia requerida '$cmd' no encontrada." >&2
    echo "💡 Guía: Instálala mediante: apt-get install -y $cmd (Linux) o brew install $cmd (macOS)." >&2
    exit 1
  }
done

# T-295: --next / --spillover en JSON (extracto, no lectura completa).
NEXT_MODE=false; SPILL_MODE=false
for arg in "${ORIGINAL_ARGS[@]:-}"; do
  [ "$arg" = "--next" ] && NEXT_MODE=true
  [ "$arg" = "--spillover" ] && SPILL_MODE=true
  [ "$arg" = "--heartbeat" ] && SPILL_MODE=heartbeat
  [ "$arg" = "--rendicion" ] && SPILL_MODE=rendicion
  [ "$arg" = "--plan-draft" ] && SPILL_MODE=plan-draft
  [ "$arg" = "--transition" ] && SPILL_MODE=transition
done
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
SPRINTS_DIR="$ROOT/docs/sprints"
INBOX_DIR="$ROOT/docs/idea-inbox"
if [ "$NEXT_MODE" = true ] || [ "$SPILL_MODE" != false ]; then
  python3 - "$ROOT" "$NEXT_MODE" "$SPILL_MODE" "${ORIGINAL_ARGS[@]}" <<'PYEOF'
import glob, json, os, re, sys
root, next_mode = sys.argv[1], sys.argv[2] == "true"
if len(sys.argv) > 3 and sys.argv[3] == "heartbeat":
    # Heartbeat solo ante bloqueo o cambio de estado, desde registros.
    import subprocess
    gcd = subprocess.run(["git","-C",root,"rev-parse","--git-common-dir"],capture_output=True,text=True).stdout.strip()
    ledger = os.path.join(gcd if os.path.isabs(gcd) else os.path.join(root,gcd), "agent-os", "sprint-ledger.jsonl") if gcd else os.path.join(root, ".agents/context/sprint-ledger.jsonl")
    last = None
    if os.path.isfile(ledger):
        for line in open(ledger, errors="ignore"):
            try: last = json.loads(line)
            except Exception: continue
    dispatched = os.path.join(root, ".agents/context/dispatched.jsonl")
    workers = []
    if os.path.isfile(dispatched):
        for line in open(dispatched, errors="ignore"):
            try:
                e = json.loads(line)
                workers.append({"task": e.get("task_id"), "status": e.get("status")})
            except Exception: continue
    blocked = bool(last and last.get("result") in ("error", "pending"))
    print(json.dumps({"status": "ok", "step": "heartbeat", "blocked": blocked,
                      "last_result": (last or {}).get("result"),
                      "workers_total": len(workers), "workers": workers[-10:]},
                     ensure_ascii=False)); sys.exit(0)
mode = sys.argv[3] if len(sys.argv) > 3 else ""
args = sys.argv[4:]
def arg_value(flag):
    return args[args.index(flag) + 1] if flag in args and args.index(flag) + 1 < len(args) else ""
if mode == "rendicion":
    # Tabla de rendición desde dispatched.jsonl: último estado por tarea.
    dispatched = os.path.join(root, ".agents/context/dispatched.jsonl")
    latest = {}
    if os.path.isfile(dispatched):
        for line in open(dispatched, errors="ignore"):
            try:
                e = json.loads(line)
                latest[e.get("task_id")] = {"task": e.get("task_id"),
                    "branch": e.get("branch"), "status": e.get("status"),
                    "dispatched_at": e.get("dispatched_at")}
            except Exception: continue
    rows = [latest[k] for k in sorted(latest) if k]
    print(json.dumps({"status":"ok","step":"rendicion","total":len(rows),
                      "rows":rows[:20]}, ensure_ascii=False)); sys.exit(0)
if mode == "plan-draft":
    # Plan-draft determinista desde el task file: objetivo, caja, criterios.
    tid = arg_value("--plan-draft")
    task_path = os.path.join(root, ".agents/tasks", f"task-{tid[2:]}.md")
    if not tid or not os.path.isfile(task_path):
        print(json.dumps({"status":"error","detail":f"sin task file para {tid}"})); sys.exit(1)
    sections, current = {}, None
    for line in open(task_path, errors="ignore"):
        if line.startswith("## "):
            current = line[3:].strip(); sections[current] = []
        elif current:
            sections[current].append(line.rstrip())
    draft = {k: "\n".join(v).strip()[:1500] for k, v in sections.items()
             if k.startswith(("Objetivo", "Caja", "Criterios", "Dependencias"))}
    print(json.dumps({"status":"ok","step":"plan-draft","task":tid,
                      "draft":draft}, ensure_ascii=False)); sys.exit(0)
if mode == "transition":
    # Transición de estado: solo el sprint file (única fuente, T-296).
    tid, to = arg_value("--transition"), arg_value("--to")
    if not tid or to not in ("done", "pending"):
        print(json.dumps({"status":"error","detail":"uso: --transition T-XXX --to done|pending"})); sys.exit(1)
    mark = "✅ Hecho" if to == "done" else "⬜ Pendiente"
    changed = None
    for path in sorted(glob.glob(os.path.join(root, "docs/sprints/sprint-*.md")),
                       key=lambda x: int(re.search(r"sprint-(\d+)", x).group(1)) if re.search(r"sprint-(\d+)", x) else 0,
                       reverse=True):
        if "research" in path: continue
        lines = open(path, errors="ignore").read().splitlines(True)
        for i, line in enumerate(lines):
            if re.match(rf"\|\s*{re.escape(tid)}\s*\|", line):
                cells = line.split("|")
                if len(cells) > 4:
                    cells[4] = f" {mark} "
                    lines[i] = "|".join(cells)
                    open(path, "w").write("".join(lines))
                    changed = os.path.basename(path)
                break
        if changed: break
    if not changed:
        print(json.dumps({"status":"error","detail":f"{tid} no está en ningún sprint"})); sys.exit(1)
    import subprocess
    gcd = subprocess.run(["git","-C",root,"rev-parse","--git-common-dir"],capture_output=True,text=True).stdout.strip()
    ledger = os.path.join(gcd if os.path.isabs(gcd) else os.path.join(root,gcd), "agent-os", "sprint-ledger.jsonl") if gcd else os.path.join(root, ".agents/context/sprint-ledger.jsonl")
    os.makedirs(os.path.dirname(ledger), exist_ok=True)
    with open(ledger, "a") as f:
        f.write(json.dumps({"step":"transition","task":tid,"result":"ok","to":to}) + "\n")
    print(json.dumps({"status":"ok","step":"transition","task":tid,"to":to,
                      "sprint":changed}, ensure_ascii=False)); sys.exit(0)
sprints = sorted(glob.glob(os.path.join(root, "docs/sprints/sprint-*.md")),
                 key=lambda x: int(re.search(r"sprint-(\d+)", x).group(1)) if re.search(r"sprint-(\d+)", x) else 0)
sprints = [s for s in sprints if "research" not in s]
if not next_mode:
    spill = []
    for path in sprints:
        for line in open(path, errors="ignore"):
            if line.strip().startswith("- [ ]"):
                spill.append({"sprint": os.path.basename(path),
                              "item": line.strip()[6:][:160]})
    print(json.dumps({"status":"ok","step":"spillover","total":len(spill),
                      "items":spill[:20]}, ensure_ascii=False)); sys.exit(0)
# Sprint activo: el de mayor número con tareas pendientes, o el pedido con --sprint NN.
objetivo = ""
args = sys.argv[4:]
if "--sprint" in args:
    objetivo = args[args.index("--sprint")+1].replace("sprint-","") if args.index("--sprint")+1 < len(args) else ""
if objetivo:
    sprints = [s for s in sprints if os.path.basename(s) == f"sprint-{objetivo}.md"]
    if not sprints:
        print(json.dumps({"status":"error","detail":f"sprint-{objetivo} no existe; no se cae a otro sprint"}, ensure_ascii=False)); sys.exit(1)
for path in reversed(sprints):
    tasks = {}
    for line in open(path, errors="ignore"):
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        m = re.fullmatch(r"`?(T-[\w]+)`?", cells[0]) if cells else None
        if m and len(cells) >= 4:
            estado = next((c for c in cells[1:] if "✅" in c or "⬜" in c or "Hecho" in c or "Pendiente" in c), cells[-1])
            tasks[m.group(1)] = {"title": cells[1] if len(cells) > 1 else "",
                                 "done": "✅" in estado or "Hecho" in estado,
                                 "deps": re.findall(r"T-[\w]+", cells[4]) if len(cells) >= 5 else []}
    text = open(path, errors="ignore").read()
    sec = re.search(r"## Régimen Operativo del Sprint(.*?)(?=\n## |\Z)", text, re.S)
    lanes = [re.findall(r"T-[\w]+", lm.group(1)) for lm in
             re.finditer(r"\*{0,2}Carril\s*\d+\*{0,2}:\*{0,2}\s*\[([^\]]+)\]", sec.group(1))] if sec else []
    ready = [tid for tid, t in tasks.items()
             if not t["done"] and all(tasks.get(d, {}).get("done", True) for d in t["deps"])]
    ordered = [t for lane in lanes for t in lane if t in ready]
    ordered += [t for t in ready if t not in ordered]
    for tid in ordered:
        t = tasks[tid]
        if True:
            extract = ""
            task_path = os.path.join(root, ".agents/tasks", f"task-{tid[2:]}.md")
            if os.path.isfile(task_path):
                lines = open(task_path, errors="ignore").read().splitlines()
                keep, inside = [], False
                for line in lines:
                    if line.startswith("## "):
                        inside = line.startswith(("## Objetivo", "## Caja", "## Criterios"))
                    if inside:
                        keep.append(line)
                extract = "\n".join(keep)[:2000]
            print(json.dumps({"status":"ok","step":"check-sprint-next",
                              "sprint": os.path.basename(path), "next": tid,
                              "title": t["title"], "extract": extract},
                             ensure_ascii=False)); sys.exit(0)
if objetivo:
    print(json.dumps({"status":"error","detail":f"sprint-{objetivo} sin tareas pendientes; no se cae a otro sprint"}, ensure_ascii=False)); sys.exit(1)
print(json.dumps({"status":"ok","step":"check-sprint-next","next":None}))
PYEOF
  exit 0
fi

ROADMAP_PATH=""
if [ -f "$ROOT/roadmap.md" ]; then
  ROADMAP_PATH="$ROOT/roadmap.md"
elif [ -f "$ROOT/ROADMAP.md" ]; then
  ROADMAP_PATH="$ROOT/ROADMAP.md"
fi

echo "=== SPRINT CONTEXT ==="

# Detección determinista de arquetipo: Core vs. Satélite ($0 tokens)
IS_CORE=false
ORIGIN_URL="$(git -C "$ROOT" config --get remote.origin.url 2>/dev/null || true)"
if [ -f "$ROOT/tests/validate-control-plane.sh" ] || [[ "$ORIGIN_URL" =~ /agent-os(\.git)?$ ]]; then
  IS_CORE=true
  echo "TIPO_PROYECTO: CORE (agent-os — núcleo del sistema)"
else
  echo "TIPO_PROYECTO: SATÉLITE (proyecto hijo consumidor)"
fi

if [ -n "$ROADMAP_PATH" ]; then
  PENDING_GLOBAL=$(grep -c "^- \\[ \\]" "$ROADMAP_PATH" 2>/dev/null || true)
  # El estandar del core es roadmap.md en minusculas (audit-repo.sh migra ROADMAP.md).
  # Reportar solo "Detectado" por coincidencia de caso ocultaba que el requisito
  # del workflow y el fichero real no coincidian.
  if [ "$(basename "$ROADMAP_PATH")" = "roadmap.md" ]; then
    echo "ROADMAP: $ROADMAP_PATH (cumple el estandar — $PENDING_GLOBAL tareas pendientes)"
  else
    echo "ROADMAP: $ROADMAP_PATH (AVISO: nombre no estandar — $PENDING_GLOBAL tareas pendientes)"
    echo "      El estandar del core es roadmap.md en minusculas (audit-repo.sh migra ROADMAP.md)."
    echo "      El prerrequisito de sprint-planning pide roadmap.md: con ROADMAP.md no se cumple."
  fi
else
  RED='\033[0;31m'
  NC='\033[0m'
  echo -e "${RED}ROADMAP: ❌ CRÍTICO — NO ENCONTRADO (debe ser roadmap.md o ROADMAP.md)${NC}"
  echo -e "${RED}Guía: Crea un archivo roadmap.md o ROADMAP.md en la raíz del proyecto para definir la dirección del backlog antes de continuar.${NC}"
  exit 1
fi

# 2. Sprint más reciente: ACTIVO primero; si no hay ninguno, el último ARCHIVADO.
# Sin mirar los archivados, con docs/sprints/ vacío la numeración se reiniciaba en
# sprint-01 y proponía pisar 14 sprints ya cerrados.
LAST_SPRINT=$(find "$SPRINTS_DIR" -maxdepth 1 -name "sprint-[0-9][0-9]*.md" \
  | grep -v -E "research|report|trial|demo" | sort -V | tail -1 || true)
LAST_ARCHIVED=$(find "$SPRINTS_DIR/_archived" -name "sprint-[0-9][0-9]*.md" 2>/dev/null \
  | grep -v -E "research|report|trial|demo" | sort -V | tail -1 || true)

# Mayor numero de sprint conocido, activo o archivado: define la continuacion.
HIGHEST_NUM=0
for f in "$LAST_SPRINT" "$LAST_ARCHIVED"; do
  [ -n "$f" ] || continue
  n=$(basename "$f" .md | grep -oE '[0-9]+' | head -1)
  [ -n "$n" ] && [ $((10#$n)) -gt "$HIGHEST_NUM" ] && HIGHEST_NUM=$((10#$n))
done
NEXT_NUM=$(printf "%02d" $((HIGHEST_NUM + 1)))

# Cálculo determinista del identificador de tarea más alto y siguiente ($0 tokens)
HIGHEST_TASK_NUM=0
if [ -d "$ROOT/.agents/tasks" ]; then
  while IFS= read -r n; do
    [ -n "$n" ] && [ "$((10#$n))" -gt "$HIGHEST_TASK_NUM" ] && HIGHEST_TASK_NUM=$((10#$n))
  done < <(find "$ROOT/.agents/tasks" -name "task-[0-9]*.md" 2>/dev/null | grep -oE '[0-9]+' || true)
fi

if [ -d "$SPRINTS_DIR" ]; then
  while IFS= read -r n; do
    [ -n "$n" ] && [ "$((10#$n))" -gt "$HIGHEST_TASK_NUM" ] && HIGHEST_TASK_NUM=$((10#$n))
  done < <(grep -rhoE "^\|[[:space:]]*T-[0-9]+" "$SPRINTS_DIR"/sprint-[0-9]*.md "$SPRINTS_DIR"/_archived/sprint-[0-9]*.md 2>/dev/null | grep -oE '[0-9]+' || true)
fi

if [ "$HIGHEST_TASK_NUM" -gt 0 ]; then
  ULTIMA_TAREA_ID=$(printf "T-%03d" "$HIGHEST_TASK_NUM")
  TAREA_SIGUIENTE_ID=$(printf "T-%03d" $((HIGHEST_TASK_NUM + 1)))
else
  ULTIMA_TAREA_ID="ninguna"
  TAREA_SIGUIENTE_ID="T-001"
fi

if [ -z "$LAST_SPRINT" ]; then
  echo "SPRINT_ACTUAL: ninguno"
  echo "SPRINT_SIGUIENTE: sprint-$NEXT_NUM"
  echo "ULTIMA_TAREA_ID: $ULTIMA_TAREA_ID"
  echo "TAREA_SIGUIENTE_ID: $TAREA_SIGUIENTE_ID"
  if [ "$HIGHEST_NUM" -gt 0 ]; then
    echo "SPRINT_MODE: CONTINUACIÓN (último cerrado: sprint-$(printf "%02d" "$HIGHEST_NUM"), ignorado sin mirar _archived/)"
  else
    echo "SPRINT_MODE: INICIALIZACIÓN"
  fi
else
  SPRINT_NAME=$(basename "$LAST_SPRINT" .md)
  SPRINT_NUM=$(echo "$SPRINT_NAME" | grep -oE '[0-9]+' | head -1)

  echo "SPRINT_ACTUAL: $LAST_SPRINT"
  echo "SPRINT_SIGUIENTE: sprint-$NEXT_NUM"
  echo "ULTIMA_TAREA_ID: $ULTIMA_TAREA_ID"
  echo "TAREA_SIGUIENTE_ID: $TAREA_SIGUIENTE_ID"

  # Conteo real de tareas completadas vs total
  TOTAL=$(grep -cE "^\|[[:space:]]*(\*\*)?T-|^-[[:space:]]*\[[ x/]\]" "$LAST_SPRINT" 2>/dev/null || true)
  DONE=$(grep -E "^\|[[:space:]]*(\*\*)?T-|^-[[:space:]]*\[[ x/]\]" "$LAST_SPRINT" 2>/dev/null | grep -cE "✅|🟢 Completada|\[x\]" || true)
  if [ "$DONE" -eq "$TOTAL" ] && [ "$TOTAL" -gt 0 ]; then
    echo "SPRINT_ESTADO: COMPLETADO ($DONE/$TOTAL ✅)"
  elif [ "$DONE" -gt 0 ]; then
    echo "SPRINT_ESTADO: PARCIAL ($DONE/$TOTAL completadas)"
  else
    echo "SPRINT_ESTADO: ACTIVO/ABIERTO ($DONE/$TOTAL completadas)"
  fi

  # 3. Spillover — tareas no completadas
  echo ""
  echo "=== SPILLOVER (tareas no completadas) ==="
  PENDIENTES=$(grep -E "^\|[[:space:]]*(\*\*)?T-|^-[[:space:]]*\[[ /]\]" "$LAST_SPRINT" 2>/dev/null \
    | grep -vE "✅|🟢 Completada|\[x\]" || true)
  if [ -z "$PENDIENTES" ]; then
    echo "(Ninguna — sprint anterior limpio ✅)"
  else
    echo "$PENDIENTES"
    YELLOW='\033[0;33m'
    NC='\033[0m'
    echo -e "${YELLOW}⚠️  INSTRUCCIÓN: Decide si arrastrar al nuevo sprint o devolver al backlog.${NC}"
  fi
fi

# 4. Idea inbox
echo ""
echo "=== IDEA INBOX ==="
if [ -d "$INBOX_DIR" ]; then
  mapfile -t INBOX_FILES < <(find "$INBOX_DIR" -maxdepth 1 -name "*.md" -type f ! -path "*/_*" 2>/dev/null | sort)
  if [ ${#INBOX_FILES[@]} -eq 0 ]; then
    echo "(Vacío)"
  else
    for f in "${INBOX_FILES[@]}"; do
      COUNT=$(grep -c "^### " "$f" 2>/dev/null || echo "0")
      echo "📄 $(basename "$f") ($COUNT ideas)"
      grep "^### " "$f" 2>/dev/null | sed 's/^### /  ↳ /' || true
    done
  fi
else
  echo "(Directorio no existe)"
fi

# 5. Git log reciente
echo ""
echo "=== GIT LOG (últimos 10 commits) ==="
git -C "$ROOT" log --oneline -10 2>/dev/null || echo "(no disponible)"

# 6. System check
echo ""
echo "=== SYSTEM CHECK ==="
LOCK="$ROOT/.agent-session.lock"
WARNINGS=0

YELLOW='\033[0;33m'
NC='\033[0m'

if [ -f "$LOCK" ]; then
  if grep -q '"status"[[:space:]]*:[[:space:]]*"active"' "$LOCK" 2>/dev/null; then
    echo -e "${YELLOW}⚠️  ALERTA: Sesión activa en .agent-session.lock — ejecuta check-session.sh primero${NC}"
    WARNINGS=$((WARNINGS + 1))
  fi
fi

UNSTAGED=$(git -C "$ROOT" diff --name-only 2>/dev/null | grep '^src/' | head -3 || true)
if [ -n "$UNSTAGED" ]; then
  echo -e "${YELLOW}⚠️  GIT: Cambios sin commitear en src/:${NC}"
  echo "$UNSTAGED" | sed 's/^/   /'
  WARNINGS=$((WARNINGS + 1))
fi

if [ -n "${LAST_SPRINT:-}" ] && [ -f "$LAST_SPRINT" ]; then
  if ! grep -qE "^\|[[:space:]]*ID[[:space:]]*\|.*\|[[:space:]]*Estado[[:space:]]*\|" "$LAST_SPRINT" 2>/dev/null; then
    echo -e "${YELLOW}⚠️  FORMATO SPRINT: $(basename "$LAST_SPRINT") no sigue la plantilla estándar (falta columna Estado).${NC}"
    WARNINGS=$((WARNINGS + 1))
  fi
fi

if [ "$WARNINGS" -eq 0 ]; then
  echo "(Sistema limpio ✅)"
fi

# Check-task mode: deterministic key=value output
if [ "$CHECK_TASK" = true ] && [ -n "$TASK_ID_CHECK" ]; then
  # Determinar estado del sprint activo
  SPRINT_STATUS="NO_ACTIVE_SPRINT"
  SPRINT_FILE=""
  IN_SPRINT=false
  HAS_TASK_FILE=false
  TASK_ARCHIVED=false
  NEXT_TASK_ID="T-001"

  # Buscar sprint activo (excluyendo research y _archived)
  ACTIVE_SPRINT=""
  if [ -d "$SPRINTS_DIR" ]; then
    ACTIVE_SPRINT=$(find "$SPRINTS_DIR" -maxdepth 1 -name "sprint-[0-9][0-9]*.md" \
      | grep -v -E "research|_archived|report|trial|demo" | sort -V | tail -1 || true)
  fi

  if [ -n "$ACTIVE_SPRINT" ]; then
    SPRINT_STATUS="ACTIVE"
    SPRINT_FILE="$(realpath --relative-to="$ROOT" "$ACTIVE_SPRINT" 2>/dev/null || basename "$ACTIVE_SPRINT")"

    # Verificar si la tarea está en la tabla del sprint
    TASK_IN_SPRINT=false
    if [ -f "$ACTIVE_SPRINT" ]; then
      if grep -qE "^\|[[:space:]]*${TASK_ID_CHECK}[[:space:]]*\|" "$ACTIVE_SPRINT" 2>/dev/null || \
         grep -qE "^\|[[:space:]]*${TASK_ID_CHECK}[[:space:]]" "$ACTIVE_SPRINT" 2>/dev/null; then
        TASK_IN_SPRINT=true
      fi
    fi

    IN_SPRINT="$TASK_IN_SPRINT"

    # Verificar task file
    TASK_FILE_PATH=""
    if [ -f "$ROOT/.agents/tasks/task-${TASK_ID_CHECK}.md" ]; then
      TASK_FILE_PATH="$ROOT/.agents/tasks/task-${TASK_ID_CHECK}.md"
      HAS_TASK_FILE=true
    elif [ -f "$ROOT/.agents/tasks/task-${TASK_ID_CHECK#T-}.md" ]; then
      TASK_FILE_PATH="$ROOT/.agents/tasks/task-${TASK_ID_CHECK#T-}.md"
      HAS_TASK_FILE=true
    fi

    # Verificar si la tarea está archivada
    if [ -f "$TASK_FILE_PATH" ] && [ -d "$ROOT/.agents/tasks/_archived" ]; then
      if [ -f "$ROOT/.agents/tasks/_archived/task-${TASK_ID_CHECK}.md" ] || \
         [ -f "$ROOT/.agents/tasks/_archived/task-${TASK_ID_CHECK#T-}.md" ]; then
        TASK_ARCHIVED=true
      fi
    fi

    # Calcular siguiente task ID
    HIGHEST_TASK_NUM=0
    if [ -d "$ROOT/.agents/tasks" ]; then
      while IFS= read -r n; do
        [ -n "$n" ] && [ "$((10#$n))" -gt "$HIGHEST_TASK_NUM" ] && HIGHEST_TASK_NUM=$((10#$n))
      done < <(find "$ROOT/.agents/tasks" -name "task-[0-9]*.md" 2>/dev/null | grep -oE '[0-9]+' || true)
    fi
    TAREA_SIGUIENTE_ID=$(printf "T-%03d" $((HIGHEST_TASK_NUM + 1)))
    NEXT_TASK_ID="$TAREA_SIGUIENTE_ID"
  fi

  # Emisión determinista key=valor o JSON
  if [ "$JSON_MODE" = true ]; then
    python3 -c "
import json, sys
data = {
    'SPRINT_STATUS': '$SPRINT_STATUS',
    'SPRINT_FILE': '$SPRINT_FILE',
    'IN_SPRINT': 'true' if '$IN_SPRINT' == 'true' else 'false',
    'HAS_TASK_FILE': '$HAS_TASK_FILE',
    'TASK_ARCHIVED': '$TASK_ARCHIVED',
    'NEXT_TASK_ID': '$NEXT_TASK_ID'
}
print(json.dumps(data))
"
  else
    echo "SPRINT_STATUS=$SPRINT_STATUS"
    echo "SPRINT_FILE=$SPRINT_FILE"
    echo "IN_SPRINT=$([ "$IN_SPRINT" = true ] && echo "true" || echo "false")"
    echo "HAS_TASK_FILE=$HAS_TASK_FILE"
    echo "TASK_ARCHIVED=$TASK_ARCHIVED"
    echo "NEXT_TASK_ID=$NEXT_TASK_ID"
  fi
fi

echo ""
echo "=== END CONTEXT ==="
