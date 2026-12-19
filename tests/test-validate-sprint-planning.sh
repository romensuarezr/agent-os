#!/usr/bin/env bash
# ==============================================================================
# tests/test-validate-sprint-planning.sh — Reproducción rojo→verde de la omisión
# del research en la planificación del Sprint 55 (T-289 ampliación).
# ==============================================================================
# Test que reproduce el fallo real: planificación sin sprint-55-research.md
# pasa en CI (green) pero debería fallar (red). Con el validador correcto,
# falla en rojo y pasa en verde cuando el research existe.
# ==============================================================================

set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
VALIDATE="$ROOT/scripts/agent/validate-sprint-planning.sh"
PASS_COUNT=0
FAIL_COUNT=0

note() { echo "  [NOTE] $*"; }
fail() { echo "  [FAIL] $*"; FAIL_COUNT=$((FAIL_COUNT + 1)); }
pass() { echo "  [PASS] $*"; PASS_COUNT=$((PASS_COUNT + 1)); }

mk_repo() {
  local r
  r=$(mktemp -d)
  git -C "$r" init -q -b main
  git -C "$r" config user.email t@t.t; git -C "$r" config user.name t
  mkdir -p "$r/docs/sprints" "$r/.agents/tasks" "$r/.agents/context"
  printf '%s' "$r"
}

cleanup_repo() {
  rm -rf "$1"
}

# ------------------------------------------------------------------------------
# T1: ROJO — planificación SIN research file -> validador debe FALLAR (exit != 0)
# ------------------------------------------------------------------------------
echo "=== T1 (ROJO): Sprint 55 SIN research file -> FAIL ==="
R=$(mk_repo)
# Sprint file
cat > "$R/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
# Task file declarado en la tabla
cat > "$R/.agents/tasks/task-289.md" <<'EOF'
# Task-289
## Caja de archivos
- `scripts/agent/validate-sprint-planning.sh`
EOF
# roadmap.md con entrada del sprint
cat > "$R/roadmap.md" <<'EOF'
# Roadmap
## Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
- T-289 Bypass ledger
EOF
# NO creamos sprint-55-research.md — ESTA ES LA OMISIÓN REAL DEL SPRINT 55

bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" 2>&1
RC=$?
if [ $RC -ne 0 ]; then
  pass "T1 validador falla correctamente sin research (exit=$RC)"
else
  fail "T1 validador DEBERÍA fallar sin research pero pasó (exit=0) — ESTE ERA EL BUG"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T2: VERDE — planificación CON research file -> validador debe PASAR (exit 0)
# ------------------------------------------------------------------------------
echo "=== T2 (VERDE): Sprint 55 CON research file -> PASS ==="
R=$(mk_repo)
cat > "$R/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
cat > "$R/.agents/tasks/task-289.md" <<'EOF'
# Task-289
## Caja de archivos
- `scripts/agent/validate-sprint-planning.sh`
EOF
cat > "$R/roadmap.md" <<'EOF'
# Roadmap
## Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
- T-289 Bypass ledger
EOF
# AHORA SÍ creamos el research file
printf '# Research\nContenido del research del sprint 55.\n' > "$R/docs/sprints/sprint-55-research.md"

bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" 2>&1
RC=$?
if [ $RC -eq 0 ]; then
  pass "T2 validador pasa correctamente con research (exit=0)"
else
  fail "T2 validador debería pasar con research, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T3: ROJO — planificación SIN task file declarado -> FAIL
# ------------------------------------------------------------------------------
echo "=== T3 (ROJO): Sprint 55 SIN task file declarado -> FAIL ==="
R=$(mk_repo)
cat > "$R/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
# NO creamos el task-289.md
cat > "$R/roadmap.md" <<'EOF'
# Roadmap
## Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
- T-289 Bypass ledger
EOF
printf '# Research\n' > "$R/docs/sprints/sprint-55-research.md"

bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" 2>&1
RC=$?
if [ $RC -ne 0 ]; then
  pass "T3 validador falla correctamente sin task file declarado (exit=$RC)"
else
  fail "T3 validador DEBERÍA fallar sin task file pero pasó (exit=0)"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T4: ROJO — planificación SIN entrada en roadmap.md -> FAIL
# ------------------------------------------------------------------------------
echo "=== T4 (ROJO): Sprint 55 SIN entrada en roadmap.md -> FAIL ==="
R=$(mk_repo)
cat > "$R/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
cat > "$R/.agents/tasks/task-289.md" <<'EOF'
# Task-289
## Caja de archivos
- `scripts/agent/validate-sprint-planning.sh`
EOF
# NO creamos roadmap.md o creamos uno sin la entrada del sprint
cat > "$R/roadmap.md" <<'EOF'
# Roadmap
## Sprint 54
- T-288 algo anterior
EOF
printf '# Research\n' > "$R/docs/sprints/sprint-55-research.md"

bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" 2>&1
RC=$?
if [ $RC -ne 0 ]; then
  pass "T4 validador falla correctamente sin entrada en roadmap (exit=$RC)"
else
  fail "T4 validador DEBERÍA fallar sin roadmap pero pasó (exit=0)"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T5: ROJO — sprint file no existe -> FAIL
# ------------------------------------------------------------------------------
echo "=== T5 (ROJO): Sprint file no existe -> FAIL ==="
R=$(mk_repo)
# No creamos sprint-55.md
cat > "$R/roadmap.md" <<'EOF'
# Roadmap
## Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
- T-289 Bypass ledger
EOF

bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" 2>&1
RC=$?
if [ $RC -ne 0 ]; then
  pass "T5 validador falla correctamente sin sprint file (exit=$RC)"
else
  fail "T5 validador DEBERÍA fallar sin sprint file pero pasó (exit=0)"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T6: Task file en _archived/ cuenta como presente
# ------------------------------------------------------------------------------
echo "=== T6: Task file archivado en _archived/ cuenta como presente ==="
R=$(mk_repo)
cat > "$R/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
# Task file SOLO en _archived/
mkdir -p "$R/.agents/tasks/_archived"
cat > "$R/.agents/tasks/_archived/task-289.md" <<'EOF'
# Task-289 (archivado)
## Caja de archivos
- `scripts/agent/validate-sprint-planning.sh`
EOF
cat > "$R/roadmap.md" <<'EOF'
# Roadmap
## Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
- T-289 Bypass ledger
EOF
printf '# Research\n' > "$R/docs/sprints/sprint-55-research.md"

bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" 2>&1
RC=$?
if [ $RC -eq 0 ]; then
  pass "T6 task file en _archived/ aceptado (exit=0)"
else
  fail "T6 task file en _archived/ debería aceptarse, exit=$RC"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T7: --json emite salida estructurada correcta
# ------------------------------------------------------------------------------
echo "=== T7: --json emite JSON válido con checks y errors ==="
R=$(mk_repo)
cat > "$R/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
# Sin research, sin task file, sin roadmap -> 4 errores
OUT=$(bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" --json 2>&1)
RC=$?
if [ $RC -ne 0 ] && echo "$OUT" | python3 -c "
import json, sys
data = json.load(sys.stdin)
assert data['status'] == 'FAIL'
assert data['checks']['sprint_file'] == True
assert data['checks']['research'] == False
assert data['checks']['task_files'] == False
assert data['checks']['roadmap'] == False
assert len(data['errors']) >= 3
print('OK')
" 2>/dev/null; then
  pass "T7 JSON output correcto con checks y errors"
else
  fail "T7 JSON output incorrecto: rc=$RC out=$OUT"
fi
cleanup_repo "$R"

# ------------------------------------------------------------------------------
# T8: roadmap.md con "Sprint 55" (número) también válido
# ------------------------------------------------------------------------------
echo "=== T8: roadmap.md con 'Sprint 55' (formato alternativo) ==="
R=$(mk_repo)
cat > "$R/docs/sprints/sprint-55.md" <<'EOF'
# Sprint 55
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
## Estado
🟡 En curso
## Tareas
| ID | D | T | E | Task file |
| T-289 | Bypass ledger | T | 2 | .agents/tasks/task-289.md |
EOF
cat > "$R/.agents/tasks/task-289.md" <<'EOF'
# Task-289
## Caja de archivos
- `scripts/agent/validate-sprint-planning.sh`
EOF
cat > "$R/roadmap.md" <<'EOF'
# Roadmap
### Sprint 55 - Bypass Ledger
- T-289
EOF
printf '# Research\n' > "$R/docs/sprints/sprint-55-research.md"

bash "$VALIDATE" --sprint docs/sprints/sprint-55.md --root "$R" 2>&1
RC=$?
if [ $RC -eq 0 ]; then
  pass "T8 roadmap con 'Sprint 55' aceptado (exit=0)"
else
  fail "T8 roadmap alternativo debería aceptarse, exit=$RC"
fi
cleanup_repo "$R"

echo "======================================================"
echo "  RESULTADO FINAL DE TESTS:"
echo "  PASS = $PASS_COUNT"
echo "  FAIL = $FAIL_COUNT"
echo "======================================================"
if [ "$FAIL_COUNT" -eq 0 ]; then
  exit 0
else
  exit 1
fi
