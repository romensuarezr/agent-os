#!/usr/bin/env python3
"""derive-lanes.py — T-295: carriles desde dependencias y cajas del sprint.
Uso: derive-lanes.py docs/sprints/sprint-N.md [--root DIR]
Salida JSON: niveles topológicos; conflicto si dos tareas del mismo nivel
comparten archivo de caja (no pueden ir en paralelo)."""
import json, os, re, sys

def parse_sprint(path):
    tasks = {}
    for line in open(path):
        m = re.match(r"\|\s*(T-[\w]+)\s*\|([^|]*)\|[^|]*\|\s*([^|]*)\|\s*([^|]*)\|", line)
        if not m:
            continue
        tid, _desc, estado, deps = m.group(1), m.group(2), m.group(3), m.group(4)
        dep_ids = re.findall(r"T-[\w]+", deps)
        tasks[tid] = {"deps": dep_ids, "done": "✅" in estado}
    return tasks

def parse_box(root, tid):
    path = os.path.join(root, ".agents/tasks", f"task-{tid[2:]}.md")
    if not os.path.isfile(path):
        path = os.path.join(root, ".agents/tasks/_archived", f"task-{tid[2:]}.md")
    if not os.path.isfile(path):
        return []
    box, inside = [], False
    for line in open(path):
        if line.startswith("## Caja de archivos"):
            inside = True
            continue
        if inside and line.startswith("## "):
            break
        if inside:
            m = re.match(r"-\s+`?([\w./-]+)`?(?:\s|\(|:|$)", line.strip())
            if m:
                box.append(m.group(1))
    return box

def main():
    if len(sys.argv) < 2:
        print(json.dumps({"status": "error", "detail": "falta sprint file"}))
        return 1
    sprint_path = sys.argv[1]
    root = os.getcwd()
    if "--root" in sys.argv:
        root = sys.argv[sys.argv.index("--root") + 1]
    tasks = parse_sprint(sprint_path)
    pending = {t: d for t, d in tasks.items() if not d["done"]}
    levels, placed = [], set(t for t, d in tasks.items() if d["done"])
    remaining = dict(pending)
    while remaining:
        ready = sorted(t for t, d in remaining.items()
                       if all(dep in placed or dep not in tasks for dep in d["deps"]))
        if not ready:
            print(json.dumps({"status": "error",
                              "detail": f"ciclo o dependencia imposible: {sorted(remaining)}"}))
            return 1
        conflicts = []
        boxes = {t: set(parse_box(root, t)) for t in ready}
        for i, a in enumerate(ready):
            for b in ready[i + 1:]:
                shared = boxes[a] & boxes[b]
                if shared:
                    conflicts.append({"tasks": [a, b], "files": sorted(shared)})
        levels.append({"level": len(levels), "tasks": ready, "conflicts": conflicts})
        placed.update(ready)
        for t in ready:
            del remaining[t]
    print(json.dumps({"status": "ok", "step": "derive-lanes", "levels": levels},
                     ensure_ascii=False))
    return 0

if __name__ == "__main__":
    sys.exit(main())
