#!/usr/bin/env bash
# git-gardener.sh — T-298 criterio 8: propuesta de borrado de ramas
# mergeadas. Dry-run por defecto; borrado solo con --confirm-delete y solo
# ramas mergeadas en la base, sin worktree asociado y fuera de intocables.
# La skill git-gardener nombra este comando; el modelo no improvisa git.
# Uso: bash scripts/agent/git-gardener.sh [--root DIR] [--base RAMA] [--confirm-delete]
set -uo pipefail
ROOT=""; BASE="main"; CONFIRM=false
while [ $# -gt 0 ]; do case "$1" in
  --root) ROOT="$2"; shift 2;;
  --base) BASE="$2"; shift 2;;
  --dry-run) shift;;
  --confirm-delete) CONFIRM=true; shift;;
  -h|--help) echo "Uso: bash scripts/agent/git-gardener.sh [--root DIR] [--base RAMA] [--confirm-delete]"; exit 0;;
  *) echo "{\"status\":\"error\",\"detail\":\"argumento desconocido: $1\"}"; exit 2;;
esac; done
[ -n "$ROOT" ] || ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
python3 - "$ROOT" "$BASE" "$CONFIRM" <<'PY'
import json, subprocess, sys
root, base, confirm = sys.argv[1], sys.argv[2], sys.argv[3] == "true"
def git(*a):
    r = subprocess.run(["git","-C",root,*a],capture_output=True,text=True)
    return r.returncode, r.stdout.strip()
_, merged = git("branch","--merged",base,"--format=%(refname:short)")
_, current = git("rev-parse","--abbrev-ref","HEAD")
_, wt = git("worktree","list","--porcelain")
wt_branches = {l.split("refs/heads/")[1] for l in wt.splitlines() if l.startswith("branch refs/heads/")}
intocables = {"main","master","develop","staging","production",base,current}
propuestas, protegidas = [], []
for b in [x.strip() for x in merged.splitlines() if x.strip()]:
    if b in intocables or b.startswith("release/"):
        protegidas.append({"rama":b,"motivo":"intocable"})
    elif b in wt_branches:
        protegidas.append({"rama":b,"motivo":"worktree asociado"})
    else:
        propuestas.append({"rama":b,"accion":f"git branch -d {b} + git push origin --delete {b}"})
borradas = []
if confirm:
    for p in propuestas:
        rc,_ = git("branch","-d",p["rama"])
        if rc == 0: borradas.append(p["rama"])
print(json.dumps({"status":"ok","base":base,"dry_run":not confirm,
                  "propuestas":propuestas,"protegidas":protegidas,"borradas":borradas},
                 ensure_ascii=False))
PY
