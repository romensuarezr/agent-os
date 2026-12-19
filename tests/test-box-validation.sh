#!/usr/bin/env bash
# test-box-validation.sh — T-298 criterio 10: caja contra el repo.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/.agents/tasks" "$TMP/scripts" "$TMP/tests"
touch "$TMP/scripts/existe.sh" "$TMP/tests/test-ok.sh"
mk_task() { cat > "$TMP/.agents/tasks/task-1.md"; }
run() { bash "$ROOT/scripts/agent/validate-sprint-planning.sh" --box .agents/tasks/task-1.md --root "$TMP" 2>&1; }
# válida: existe + nuevo declarado + test en caja
mk_task <<'EOF'
# Task-1
## Caja de archivos
- scripts/existe.sh
- scripts/nuevo.sh (NUEVO)
- tests/test-ok.sh
## Criterios
- [ ] algo — test: `bash tests/test-ok.sh`
EOF
run >/dev/null || { echo "FAIL caja válida rechazada"; run; exit 1; }
echo "PASS caja válida"
# inventada: no existe ni declarado
mk_task <<'EOF'
# Task-1
## Caja de archivos
- scripts/inventado.sh
- tests/test-ok.sh
## Criterios
- [ ] algo — test: `bash tests/test-ok.sh`
EOF
if run >"$TMP/out" 2>&1; then echo "FAIL caja inventada aceptada"; exit 1; fi
grep -q "scripts/inventado.sh no existe" "$TMP/out" || { echo "FAIL sin hueco literal"; cat "$TMP/out"; exit 1; }
echo "PASS caja inventada rechazada con hueco literal"
# nuevo que ya existe
mk_task <<'EOF'
# Task-1
## Caja de archivos
- scripts/existe.sh (NUEVO)
- tests/test-ok.sh
## Criterios
- [ ] algo — test: `bash tests/test-ok.sh`
EOF
if run >"$TMP/out" 2>&1; then echo "FAIL nuevo-existente aceptado"; exit 1; fi
grep -q "declarado (NUEVO) pero ya existe" "$TMP/out" || { echo "FAIL sin hueco literal"; cat "$TMP/out"; exit 1; }
echo "PASS nuevo que ya existe rechazado"
# test de criterio fuera de caja
mk_task <<'EOF'
# Task-1
## Caja de archivos
- scripts/existe.sh
## Criterios
- [ ] algo — test: `bash tests/test-ok.sh`
EOF
if run >"$TMP/out" 2>&1; then echo "FAIL test fuera de caja aceptado"; exit 1; fi
grep -q "test de criterio fuera de la caja: tests/test-ok.sh" "$TMP/out" || { echo "FAIL sin hueco literal"; cat "$TMP/out"; exit 1; }
echo "PASS test fuera de caja rechazado"
# materialize rechaza propuesta con caja inventada sin escribir
cat > "$TMP/propuesta.json" <<'EOF'
{"sprint":{"number":99,"title":"fixture","regime":"Tarea a tarea (Clásico)"},
 "research":"# research",
 "tasks":[{"id":"T-901","title":"x","box":["scripts/inventado.sh","tests/test-ok.sh"],
           "criteria":[{"text":"algo","test":"bash tests/test-ok.sh"}],"deps":[]}]}
EOF
if (cd "$TMP" && bash "$ROOT/scripts/agent/materialize-sprint.sh" propuesta.json --root "$TMP") >"$TMP/out" 2>&1; then
  echo "FAIL materialize aceptó caja inventada"; exit 1
fi
grep -q "scripts/inventado.sh no existe" "$TMP/out" || { echo "FAIL materialize sin hueco"; cat "$TMP/out"; exit 1; }
[ ! -e "$TMP/docs/sprints/sprint-99.md" ] || { echo "FAIL materialize escribió pese al error"; exit 1; }
echo "PASS materialize valida antes de escribir"
echo "OK test-box-validation"
# rutas que salen del repo rechazadas
mk_task <<'EOF'
# Task-1
## Caja de archivos
- /etc/hostname
- ../fuera.txt (NUEVO)
## Criterios
- [ ] algo — test: `bash tests/test-ok.sh`
EOF
if run >"$TMP/out" 2>&1; then echo "FAIL ruta fuera del repo aceptada"; exit 1; fi
grep -q "sale de la raíz del repo" "$TMP/out" || { echo "FAIL sin hueco literal"; cat "$TMP/out"; exit 1; }
echo "PASS rutas absolutas y .. rechazadas"
# test Python de criterio fuera de caja
mk_task <<'EOF'
# Task-1
## Caja de archivos
- scripts/existe.sh
## Criterios
- [ ] algo — test: `python3 tests/test_ok.py`
EOF
if run >"$TMP/out" 2>&1; then echo "FAIL test py fuera de caja aceptado"; exit 1; fi
grep -q "test de criterio fuera de la caja: tests/test_ok.py" "$TMP/out" || { echo "FAIL sin hueco literal"; cat "$TMP/out"; exit 1; }
echo "PASS test Python fuera de caja rechazado"
