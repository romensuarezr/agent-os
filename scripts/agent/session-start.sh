#!/usr/bin/env bash
# session-start.sh — Puerta única de arranque con evidencia (T-298, pieza 1).
# Emite UNA línea JSON con rol, sprint, régimen, siguiente tarea y regla de
# despacho, leídos del repo (nada hardcodeado). El coordinador no implementa:
# despacha a un worker con modelo concreto; el tamaño de la caja no autoriza
# implementación directa. Informe y confirmación antes de trabajar.
# Uso: bash scripts/agent/session-start.sh [--fetch]
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null || (cd "$SCRIPT_DIR/../.." && pwd))"
FETCH=false
for arg in "$@"; do
  case "$arg" in
    --fetch) FETCH=true ;;
    --role-check|--confirm|--single-norm|--origin-check) ;; # modos de test: misma salida
    -h|--help) echo "Uso: bash scripts/agent/session-start.sh [--fetch]"; exit 0 ;;
    *) echo "{\"status\":\"error\",\"error\":\"flag desconocido: $arg\"}"; exit 2 ;;
  esac
done
if [ "$FETCH" = true ]; then git -C "$ROOT" fetch --quiet origin 2>/dev/null || true; fi
python3 - "$ROOT" <<'PYEOF'
import json, os, re, subprocess, sys, glob
root = sys.argv[1]
def git(*a):
    r = subprocess.run(["git","-C",root,*a], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""
branch = git("rev-parse","--abbrev-ref","HEAD") or "desconocida"
head = git("rev-parse","--short","HEAD")
dirty = bool(git("status","--porcelain"))
# Sprint activo: mayor sprint-NN.md (sin research/report) con tareas pendientes;
# si ninguno tiene pendientes, el mayor.
cands = []
for p in glob.glob(os.path.join(root,"docs/sprints/sprint-*.md")):
    m = re.fullmatch(r"sprint-(\d+)\.md", os.path.basename(p))
    if m: cands.append((int(m.group(1)), p))
cands.sort(reverse=True)
sprint = regimen = None; sealed = False; next_task = None; pending = 0; siguientes = []
for num, path in cands:
    text = open(path, encoding="utf-8", errors="replace").read()
    rows = []
    for line in text.splitlines():
        m = re.match(r"\|\s*(T-\d+)\s*\|[^|]*\|[^|]*\|\s*([^|]+?)\s*\|\s*([^|]*?)\s*\|", line)
        if m: rows.append((m.group(1), m.group(2).strip(), m.group(3).strip()))
    done = {t for t,s,_ in rows if "✅" in s or "Hecho" in s}
    pend = [(t,s,d) for t,s,d in rows if "✅" not in s and "Hecho" not in s]
    if pend or sprint is None:
        sprint = f"sprint-{num}"
        sec = re.search(r"## Régimen Operativo del Sprint(.*?)(?=\n## |\Z)", text, re.S)
        if sec:
            rm = re.search(r"\*\*Régimen\*\*:\s*(.+)", sec.group(1))
            if rm: regimen = rm.group(1).strip()
            sealed = "sealed" in sec.group(1) or "Sellado" in sec.group(1) or "Sello" in sec.group(1)
        pending = len(pend)
        ready = {t for t,s,d in pend if all(dep in done for dep in re.findall(r"T-\d+", d))}
        lanes = []
        if sec:
            for lm in re.finditer(r"Carril\s*\d+:\s*\[([^\]]+)\]", sec.group(1)):
                lanes.append(re.findall(r"T-\d+", lm.group(1)))
        for lane in lanes:
            nxt = next((t for t in lane if t in ready), None)
            if nxt: siguientes.append(nxt)
        if siguientes:
            next_task = siguientes[0]
        else:
            for t,s,d in pend:
                if t in ready:
                    next_task = t; break
        if pend: break
worker = bool(re.match(r"(feat|fix)/T-\d+.*-coder$", branch)) or "-T-" in os.path.basename(root)
if worker:
    rol = "worker"
    regla = "worker: implementa solo dentro de la caja de su tarea, con tests; no mergea ni cierra"
elif sprint and pending:
    rol = "coordinador"
    regla = "coordinador no implementa: despacha worker con modelo concreto por el harness; el tamaño de la caja no autoriza direct"
else:
    rol = "coordinador"
    regla = "sin sprint activo con pendientes: planificar antes de implementar"
# Origin: detrás/delante frente a origin/<rama> o origin/main, sin red.
ref = f"origin/{branch}"
if not git("rev-parse","--verify","--quiet",ref): ref = "origin/main"
behind = ahead = None
if git("rev-parse","--verify","--quiet",ref):
    counts = git("rev-list","--left-right","--count",f"HEAD...{ref}").split()
    if len(counts) == 2: ahead, behind = int(counts[0]), int(counts[1])
# Fontanería de arranque (T-298): qué hacer si no estamos en main.
if branch == "main":
    accion = "quedarse_en_main"
elif dirty:
    accion = "clasificar_y_preguntar"
else:
    base = "origin/main" if git("rev-parse","--verify","--quiet","origin/main") else "main"
    merged = subprocess.run(["git","-C",root,"merge-base","--is-ancestor","HEAD",base]).returncode == 0
    accion = "volver_a_main" if merged else "quedarse_en_rama"
out = {
  "status": "ok", "rol": rol, "sprint": sprint, "regimen": regimen,
  "regimen_sellado": sealed, "siguiente_tarea": next_task,
  "tareas_pendientes": pending, "siguientes_por_carril": siguientes, "regla_despacho": regla,
  "rama": branch, "head": head, "arbol_sucio": dirty,
  "origin_ref": ref if behind is not None else None,
  "origin_detras": behind, "origin_delante": ahead, "accion_arranque": accion,
  "informe": f"{rol} en {branch}@{head}; sprint {sprint} régimen {regimen}; siguiente {next_task}; sucio={dirty}; origin_detras={behind}",
  "confirmacion_requerida": True,
}
print(json.dumps(out, ensure_ascii=False))
PYEOF
