#!/usr/bin/env bash
# test-session-start.sh — T-298 pieza 1: puerta de arranque (criterios 1-5).
# Uso: bash tests/test-session-start.sh [--role-check|--confirm|--single-norm|--origin-check]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="${1:-all}"
fail() { echo "FAIL: $1"; exit 1; }
assert_json() { # $1=json $2=expr-python-sobre-d
  python3 -c "import json,sys; d=json.loads(sys.argv[1]); assert $2, d" "$1" || fail "assert: $2 en $1"
}
mk_fixture() {
  local dir="$1"
  mkdir -p "$dir/docs/sprints" "$dir/scripts/agent/lib"
  cp "$ROOT/scripts/agent/session-start.sh" "$dir/scripts/agent/"
  cp "$ROOT/scripts/agent/check-session.sh" "$dir/scripts/agent/"
  cp "$ROOT/scripts/agent/lib/cli-help.sh" "$dir/scripts/agent/lib/"
  cat > "$dir/docs/sprints/sprint-99.md" <<'EOF'
# Sprint 99 — fixture
## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| T-900 | hecha | S | ✅ Hecho | — | `.agents/tasks/task-900.md` |
| T-901 | siguiente | S | ⬜ Pendiente | T-900 | `.agents/tasks/task-901.md` |
| T-902 | bloqueada | S | ⬜ Pendiente | T-901 | `.agents/tasks/task-902.md` |
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
- **Sello**: sealed (2026-12-19 00:00 UTC)
EOF
  git -C "$dir" init -q -b main
  git -C "$dir" config user.email t@t; git -C "$dir" config user.name t
  git -C "$dir" add -A; git -C "$dir" commit -qm fixture
}
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mk_fixture "$TMP/repo"
OUT="$(cd "$TMP/repo" && bash scripts/agent/session-start.sh)"
[ "$(printf '%s' "$OUT" | wc -l)" -eq 0 ] || fail "JSON no es una línea"
assert_json "$OUT" "d['rol']=='coordinador' and d['sprint']=='sprint-99' and d['regimen']=='Tarea a tarea (Clásico)' and d['regimen_sellado'] is True and d['siguiente_tarea']=='T-901' and d['tareas_pendientes']==2"
echo "PASS criterio1 JSON una línea leído del repo"
if [ "$MODE" = all ] || [ "$MODE" = --role-check ]; then
  assert_json "$OUT" "'coordinador no implementa' in d['regla_despacho']"
  git -C "$TMP/repo" checkout -qb feat/T-901-coder
  WOUT="$(cd "$TMP/repo" && bash scripts/agent/session-start.sh --role-check)"
  assert_json "$WOUT" "d['rol']=='worker' and 'caja' in d['regla_despacho']"
  git -C "$TMP/repo" checkout -q main
  echo "PASS criterio2 rol declarado coordinador/worker"
fi
if [ "$MODE" = all ] || [ "$MODE" = --confirm ]; then
  assert_json "$OUT" "d['confirmacion_requerida'] is True and 'T-901' in d['informe']"
  echo "PASS criterio3 informe y confirmación"
fi
if [ "$MODE" = all ] || [ "$MODE" = --single-norm ]; then
  assert_json "$OUT" "'tamaño de la caja no autoriza' in d['regla_despacho']"
  grep -q "norma única" "$ROOT/.agents/workflows/session-start.md" || fail "workflow sin norma única"
  if grep -qE "Umbral \(<= 3 archivos\)|Caja > 3 archivos" "$ROOT/.agents/workflows/session-start.md"; then
    fail "workflow conserva umbral de 3 archivos"
  fi
  echo "PASS criterio4 norma única frente a regla de 3 archivos"
fi
if [ "$MODE" = all ] || [ "$MODE" = --origin-check ]; then
  git init -q --bare "$TMP/origin.git"
  git -C "$TMP/repo" remote add origin "$TMP/origin.git"
  git -C "$TMP/repo" push -q origin HEAD:main
  git clone -q "$TMP/origin.git" "$TMP/otro" 2>/dev/null
  git -C "$TMP/otro" config user.email t@t; git -C "$TMP/otro" config user.name t
  git -C "$TMP/otro" checkout -qB main origin/main; git -C "$TMP/otro" commit -q --allow-empty -m avance; git -C "$TMP/otro" push -q origin HEAD:main
  COUT="$(cd "$TMP/repo" && bash scripts/agent/check-session.sh --non-interactive --fetch)"
  printf '%s\n' "$COUT" | grep -q "ORIGIN_STATUS rama=main ref=origin/main detras=1 delante=0" \
    || fail "check-session sin ORIGIN_STATUS detras=1: $COUT"
  grep -q "check-session.sh" "$ROOT/.agents/workflows/sprint-planning.md" \
    || fail "sprint-planning no consume check-session.sh"
  echo "PASS criterio5 check de origin consumido por sprint-planning"
fi
if [ "$MODE" = all ]; then
  # Fontanería: rama sucia clasifica y pregunta; limpia mergeada vuelve a main
  git -C "$TMP/repo" checkout -qb feat/sucia 2>/dev/null || git -C "$TMP/repo" checkout -q feat/sucia
  echo resto > "$TMP/repo/resto.txt"
  SOUT="$(cd "$TMP/repo" && bash scripts/agent/session-start.sh)"
  assert_json "$SOUT" "d['accion_arranque'] == 'clasificar_y_preguntar'"
  rm "$TMP/repo/resto.txt"
  SOUT="$(cd "$TMP/repo" && bash scripts/agent/session-start.sh)"
  assert_json "$SOUT" "d['accion_arranque'] == 'volver_a_main'"
  grep -q "accion_arranque" "$ROOT/.agents/workflows/session-start.md" || fail "workflow sin fontanería de arranque"
  echo "PASS fontanería de arranque sucia/mergeada"
fi
if [ "$MODE" = all ]; then
  # Carriles sellados mandan sobre el orden de tabla
  cat >> "$TMP/repo/docs/sprints/sprint-99.md" <<'EOF2'
- Carril 1: [T-900 → T-902]
- Carril 2: [T-901]
EOF2
  sed -i 's/| T-902 | bloqueada | S | ⬜ Pendiente | T-901 |/| T-902 | bloqueada | S | ⬜ Pendiente | T-900 |/' "$TMP/repo/docs/sprints/sprint-99.md"
  LOUT="$(cd "$TMP/repo" && bash scripts/agent/session-start.sh)"
  assert_json "$LOUT" "d['siguiente_tarea']=='T-902' and d['siguientes_por_carril']==['T-902','T-901']"
  echo "PASS siguiente tarea por carriles sellados"
fi
if [ "$MODE" = all ]; then
  # Sprint objetivo, filas/carriles con backticks y negritas, fail-closed
  cat > "$TMP/repo/docs/sprints/sprint-98.md" <<'EOF3'
# Sprint 98 — fixture menor
## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| `T-800` | menor | S | ⬜ Pendiente | — | `.agents/tasks/task-800.md` |
## Régimen Operativo del Sprint
- **Régimen**: Tarea a tarea (Clásico)
- **Sello**: sealed (2026-12-19 00:00 UTC)
- **Carril 1:** [`T-800`]
EOF3
  OOUT="$(cd "$TMP/repo" && bash scripts/agent/session-start.sh --sprint 98)"
  assert_json "$OOUT" "d['sprint']=='sprint-98' and d['siguiente_tarea']=='T-800' and d['siguientes_por_carril']==['T-800'] and 99 in d['otros_sprints_con_pendientes']"
  if (cd "$TMP/repo" && bash scripts/agent/session-start.sh --sprint 97 >/dev/null 2>&1); then
    fail "--sprint inexistente no falló cerrado"
  fi
  echo "PASS sprint objetivo, backticks/negritas y fail-closed"
fi
if [ "$MODE" = all ]; then
  # Tabla de 4 columnas ID/Fase/Objetivo/Estado (actas viejas de satélite)
  cat > "$TMP/repo/docs/sprints/sprint-97.md" <<'EOF4'
# Sprint 97 — fixture 4 columnas
| ID | Fase | Objetivo | Estado |
|---|---|---|---|
| `T-700` | Cierre | hecho | ✅ Hecho |
| `T-701` | Cierre | pendiente | ⬜ Pendiente |
EOF4
  FOUT="$(cd "$TMP/repo" && bash scripts/agent/session-start.sh --sprint 97)"
  assert_json "$FOUT" "d['sprint']=='sprint-97' and d['siguiente_tarea']=='T-701' and d['tareas_pendientes']==1"
  echo "PASS tabla de 4 columnas"
fi
echo "OK test-session-start ($MODE)"
