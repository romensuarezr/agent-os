#!/usr/bin/env bash
# close-session.sh — T-298 criterios 6 y 13: cierre de sesión con árbol
# limpio o clasificado. Solo lectura por defecto: clasifica cada cambio y
# propone acción; nunca commitea ni borra sin --confirm-delete explícito,
# y aun así solo borra lo clasificado como implementación sin commitear
# o sin trackear que el operador nombre con --delete <ruta>.
# Uso: bash scripts/agent/close-session.sh [--root DIR] [--delete RUTA ... --confirm-delete]
set -uo pipefail
ROOT=""; CONFIRM=false; DELETES=()
while [ $# -gt 0 ]; do case "$1" in
  --root) ROOT="$2"; shift 2;;
  --clean-tree|--propose-delete) shift;;
  --delete) DELETES+=("$2"); shift 2;;
  --confirm-delete) CONFIRM=true; shift;;
  -h|--help) echo "Uso: bash scripts/agent/close-session.sh [--root DIR] [--delete RUTA ... --confirm-delete]"; exit 0;;
  *) echo "{\"status\":\"error\",\"detail\":\"argumento desconocido: $1\"}"; exit 2;;
esac; done
[ -n "$ROOT" ] || ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
python3 - "$ROOT" "$CONFIRM" "${DELETES[@]:-}" <<'PY'
import json, os, subprocess, sys
root, confirm, deletes = sys.argv[1], sys.argv[2] == "true", [d for d in sys.argv[3:] if d]
def git(*a):
    return subprocess.run(["git","-C",root,*a],capture_output=True,text=True).stdout
branch = git("rev-parse","--abbrev-ref","HEAD").strip()
head = git("rev-parse","--short","HEAD").strip()
items = []
for line in git("status","--porcelain","--untracked-files=all").splitlines():
    code, path = line[:2], line[3:].strip().strip('"')
    if "ledger" in path or path.endswith("dispatched.jsonl"):
        clase, propuesta = "ledger", "declarar: ledger fuera del árbol (pieza 3) o commit de registro"
    elif code == "??" and (path.startswith(("scripts/","tests/","src/","app/")) or path.endswith((".sh",".py",".mjs",".js",".ts"))):
        clase, propuesta = "implementacion_sin_commitear", "proponer borrar: implementación dejada por un agente parado no queda para el siguiente"
    elif code == "??":
        clase, propuesta = "sin_trackear", "declarar o borrar con confirmación"
    else:
        clase, propuesta = "modificado", "commitear en su rama o declarar suciedad"
    items.append({"ruta":path,"estado":code.strip() or "?","clase":clase,"propuesta":propuesta})
deleted = []
if deletes:
    if not confirm:
        print(json.dumps({"status":"error","detail":"--delete exige --confirm-delete del operador"},ensure_ascii=False)); sys.exit(2)
    allowed = {i["ruta"] for i in items if i["clase"] in ("implementacion_sin_commitear","sin_trackear")}
    for d in deletes:
        if d not in allowed:
            print(json.dumps({"status":"error","detail":f"{d} no está clasificado como borrable; no se borra"},ensure_ascii=False)); sys.exit(2)
        os.remove(os.path.join(root,d)); deleted.append(d)
    items = [i for i in items if i["ruta"] not in deleted]
print(json.dumps({"status":"ok","rama":branch,"head":head,"arbol_limpio":not items,
                  "clasificados":items,"borrados":deleted,
                  "cierre":"limpio" if not items else "clasificado"},ensure_ascii=False))
PY
