#!/usr/bin/env bash
# materialize-sprint.sh — T-295: propuesta aprobada en JSON -> sprint file,
# research, task files y roadmap. Valida completitud antes de escribir:
# sin research o con tarea sin caja/criterio+test, aborta sin estado parcial.
# Uso: materialize-sprint.sh propuesta.json [--root DIR]
set -uo pipefail
PROPOSAL="${1:-}"; ROOT="$(pwd)"
[ "${2:-}" = "--root" ] && ROOT="$3"
[ -n "$PROPOSAL" ] && [ -f "$PROPOSAL" ] || { echo '{"status":"error","detail":"falta propuesta.json"}'; exit 1; }
python3 - "$PROPOSAL" "$ROOT" <<'PY'
import json, os, re, sys, time
T0 = time.time()
proposal_path, root = sys.argv[1], sys.argv[2]
try:
    p = json.load(open(proposal_path))
except Exception as e:
    print(json.dumps({"status":"error","detail":f"JSON ilegible: {e}"})); sys.exit(1)
sprint = p.get("sprint") or {}
num, title = sprint.get("number"), sprint.get("title")
research = p.get("research")
tasks = p.get("tasks") or []
errors = []
if not isinstance(num, int) or num <= 0: errors.append("sprint.number debe ser entero positivo")
if not title or "|" in str(title) or "\n" in str(title): errors.append("sprint.title inválido")
if not research or not str(research).strip(): errors.append("research obligatorio: sin research no hay sprint")
if not tasks: errors.append("sin tareas")
ids = set()
for t in tasks:
    tid = t.get("id")
    if not tid or not re.fullmatch(r"T-\d+[a-z]?", str(tid)) or tid in ids:
        errors.append(f"id inválido o duplicado: {tid}")
    ids.add(tid)
    if not t.get("title") or "|" in str(t["title"]) or "\n" in str(t["title"]):
        errors.append(f"{tid} título inválido (sin | ni saltos)")
    if not t.get("box"): errors.append(f"{tid} sin caja de archivos")
    # T-298: caja validada contra el repo antes de escribir nada.
    box_paths = set()
    for entry in t.get("box") or []:
        if isinstance(entry, dict):
            rel, declared_new = entry.get("path",""), bool(entry.get("new"))
        else:
            m = re.match(r"`?([^`\s]+)`?\s*(\((?:NUEVO|nuevo)\))?$", str(entry).strip())
            rel, declared_new = (m.group(1), bool(m.group(2))) if m else (str(entry), False)
        box_paths.add(rel)
        norm = os.path.normpath(rel)
        if os.path.isabs(rel) or norm == ".." or norm.startswith("../"):
            errors.append(f"{tid} caja: {rel} sale de la raíz del repo: solo rutas relativas dentro del repo")
            continue
        exists = os.path.exists(os.path.join(root, rel))
        if declared_new and exists:
            errors.append(f"{tid} caja: {rel} declarado (NUEVO) pero ya existe en el repo")
        elif not declared_new and not exists:
            errors.append(f"{tid} caja: {rel} no existe en el repo ni está declarado (NUEVO)")
    for c in t.get("criteria") or []:
        for test in re.findall(r"(tests/[A-Za-z0-9_./-]+\.(?:sh|py|mjs|js))", str(c.get("test",""))):
            if test not in box_paths:
                errors.append(f"{tid} test de criterio fuera de la caja: {test}")
    criteria = t.get("criteria") or []
    if not criteria: errors.append(f"{tid} sin criterios")
    for c in criteria:
        if not c.get("text") or not c.get("test"):
            errors.append(f"{tid} criterio sin comando/test: {c}")
    for dep in t.get("deps") or []:
        if not re.fullmatch(r"T-\d+[a-z]?", str(dep)):
            errors.append(f"{tid} dependencia inválida: {dep}")
if errors:
    print(json.dumps({"status":"error","detail":"; ".join(errors)}, ensure_ascii=False))
    sys.exit(1)

sprint_rel = f"docs/sprints/sprint-{num}.md"
research_rel = f"docs/sprints/sprint-{num}-research.md"
for rel in [sprint_rel, research_rel] + [f".agents/tasks/task-{t['id'][2:]}.md" for t in tasks]:
    if os.path.exists(os.path.join(root, rel)):
        print(json.dumps({"status":"error","detail":f"ya existe {rel}: no sobrescribo"}))
        sys.exit(1)

regime = sprint.get("regime", "Régimen Desatendido A")
decision_rows = [f"| {d.get('decision','')} | {d.get('options','')} | {d.get('recommendation','')} | {d.get('decided','')} |" for d in (p.get('decisions') or [])]
rows = []
for t in tasks:
    deps = ", ".join(t.get("deps") or []) or "—"
    rows.append(f"| {t['id']} | {t['title']} | {t.get('size','M')} | ⬜ Pendiente | {deps} | `.agents/tasks/task-{t['id'][2:]}.md` |")
sprint_md = f"""# Sprint {num} — {title}

## Estado
🟡 En curso (materializado por materialize-sprint.sh desde propuesta aprobada)

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
""" + "\n".join(rows) + f"""

## Régimen Operativo del Sprint
- **Régimen**: {regime}
- **Sello**: pendiente de confirmación del operador

## Notas de planning
- **Regla vinculante de planificación**: El PR de planning de este sprint lo mergea el operador personalmente en GitHub; el coordinador no lo mergea.
- Research: `{research_rel}`.

## Ventanas de decisión
| Decisión | Opciones | Recomendación | Decidido |
|---|---|---|---|
{chr(10).join(decision_rows) or '| (sin decisiones) | | | |'}
"""
if p.get("issue"):
    sprint_md = sprint_md.replace("## Objetivo", f"Fuente: issue #{p['issue']}\n\n## Objetivo", 1)
research_md = research if research.strip().startswith("#") else f"# Sprint {num} — Research\n\n{research}\n"

def task_md(t):
    box = "\n".join(f"- {f}" for f in t["box"])
    criteria = "\n".join(f"- [ ] {c['text']} — test: `{c['test']}`" for c in t["criteria"])
    deps = ", ".join(t.get("deps") or []) or "—"
    return f"""# Task-{t['id'][2:]}: {t['title']}

## Objetivo
{t.get('objective', t['title'])}

## Caja de archivos
{box}

## Criterios
{criteria}

## Dependencias
{deps}
"""

written = []
def write(rel, content):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f: f.write(content)
    written.append(rel)

write(sprint_rel, sprint_md)
write(research_rel, research_md)
for t in tasks:
    write(f".agents/tasks/task-{t['id'][2:]}.md", task_md(t))

roadmap = os.path.join(root, "roadmap.md")
line = p.get("roadmap_line") or f"- **Sprint {num}**: {title}. 🟡 En curso. Ver `{sprint_rel}`."
if os.path.isfile(roadmap):
    text = open(roadmap).read()
    if f"Sprint {num}" not in text:
        with open(roadmap, "a") as f:
            if not text.endswith("\n"): f.write("\n")
            f.write(line + "\n")
        written.append("roadmap.md")
else:
    write("roadmap.md", "# Roadmap\n\n" + line + "\n")

out = json.dumps({"status":"ok","step":"materialize-sprint","sprint":num,
                  "written":written}, ensure_ascii=False)
import subprocess as _sp
_common = _sp.run(["git","-C",root,"rev-parse","--git-common-dir"],capture_output=True,text=True).stdout.strip() or ".git"
if not os.path.isabs(_common): _common = os.path.join(root, _common)
ledger = os.environ.get("SPRINT_LEDGER") or os.path.join(_common, "agent-os", "sprint-ledger.jsonl")
os.makedirs(os.path.dirname(ledger), exist_ok=True)
with open(ledger, "a") as f:
    f.write(json.dumps({"step":"materialize-sprint","result":"ok",
                        "duration_ms":int((time.time()-T0)*1000),
                        "output_bytes":len(out)}) + "\n")
print(out)
PY
