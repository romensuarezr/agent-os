#!/usr/bin/env bash
# test-sprint-regime.sh — T-298 criterio 11: régimen en una sola sección.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/docs/sprints" "$TMP/.agents/tasks" "$TMP/scripts" "$TMP/tests"
touch "$TMP/scripts/existe.sh" "$TMP/tests/test-ok.sh"
cat > "$TMP/propuesta.json" <<'EOF'
{"sprint":{"number":99,"title":"fixture","regime":"Tarea a tarea (Clásico)"},
 "research":"# research",
 "tasks":[{"id":"T-901","title":"x","box":["scripts/existe.sh","tests/test-ok.sh"],
           "criteria":[{"text":"algo","test":"bash tests/test-ok.sh"}],"deps":[]}]}
EOF
(cd "$TMP" && bash "$ROOT/scripts/agent/materialize-sprint.sh" propuesta.json --root "$TMP" >/dev/null)
grep -q "^## Régimen Operativo del Sprint" "$TMP/docs/sprints/sprint-99.md" || { echo "FAIL sin sección de régimen"; exit 1; }
if grep -q "Régimen Operativo.*Tarea a tarea" "$TMP/docs/sprints/sprint-99.md" && \
   [ "$(grep -c 'Tarea a tarea' "$TMP/docs/sprints/sprint-99.md")" -ne 1 ]; then
  echo "FAIL régimen duplicado fuera de su sección"; exit 1
fi
echo "PASS materialize escribe régimen solo en su sección"
# validate acepta el sprint materializado
echo "- **Sprint 99**: fixture." > "$TMP/roadmap.md"
bash "$ROOT/scripts/agent/validate-sprint-planning.sh" --sprint docs/sprints/sprint-99.md --root "$TMP" >/dev/null \
  || { echo "FAIL validate rechaza sprint materializado"; exit 1; }
echo "PASS validate acepta régimen en una sección"
# régimen duplicado y distinto = FAIL
python3 - "$TMP/docs/sprints/sprint-99.md" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
s=s.replace("## Notas de planning","## Notas de planning\n- **Régimen Operativo**: Desatendida.")
open(p,"w").write(s)
PY
if bash "$ROOT/scripts/agent/validate-sprint-planning.sh" --sprint docs/sprints/sprint-99.md --root "$TMP" >"$TMP/out" 2>&1; then
  echo "FAIL régimen duplicado distinto aceptado"; exit 1
fi
grep -q "régimen duplicado y distinto" "$TMP/out" || { echo "FAIL sin hueco literal"; cat "$TMP/out"; exit 1; }
echo "PASS régimen duplicado distinto rechazado"
# sin sección = FAIL (sin saltos)
python3 - "$TMP/docs/sprints/sprint-99.md" <<'PY'
import re,sys
p=sys.argv[1]; s=open(p).read()
s=re.sub(r"## Régimen Operativo del Sprint.*?(?=\n## )","",s,flags=re.S)
open(p,"w").write(s)
PY
if bash "$ROOT/scripts/agent/validate-sprint-planning.sh" --sprint docs/sprints/sprint-99.md --root "$TMP" >"$TMP/out" 2>&1; then
  echo "FAIL sin sección aceptado"; exit 1
fi
grep -q "falta la sección" "$TMP/out" || { echo "FAIL sin hueco literal"; cat "$TMP/out"; exit 1; }
echo "PASS sin sección de régimen rechazado"
echo "OK test-sprint-regime"
