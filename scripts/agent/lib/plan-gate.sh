#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/lib/plan-gate.sh — Gate plan-en-base + dependencias (T-281)
# ==============================================================================
# Fuente única del gate que antes vivía inline en worktree-dispatch.sh:
# no se despacha un worker si el plan (task file + research del sprint) no
# está ya en el commit base, ni si una dependencia declarada no está cerrada.
#
# Todo se lee de la BASE (git cat-file/show sobre $BASE_REF): sprint activo,
# task file del sprint y research. Nunca del working tree editable, que el
# propio worker podría manipular para auto-aprobarse (auditoría PR #40).
#
# Uso (source, no ejecutable):
#   plan_gate_check <task_id> <base_ref> <sprint_rel>
#     -> 0 si el plan está en la base y las dependencias están ✅ en el
#        sprint de la base; !=0 en caso contrario (mensaje por stderr,
#        o JSON si PLAN_GATE_JSON=true).
# Salidas opcionales (graduadas en variables del caller):
#   PLAN_GATE_TASK_REL   ruta del task file resuelta en la base
#   PLAN_GATE_ERROR      mensaje de error literal
# ==============================================================================

plan_gate_check() {
  local pg_task_id="$1" pg_base="$2" pg_sprint_rel="$3"
  PLAN_GATE_TASK_REL="" PLAN_GATE_ERROR=""
  local pg_sprint_base pg_research_rel pg_task_rel pg_dep pg_sprint_txt

  _plan_gate_fail() {
    PLAN_GATE_ERROR="$1"
    if [ "${PLAN_GATE_JSON:-false}" = "true" ]; then
      TASK_PLAN_ID="$pg_task_id" TASK_PLAN_MSG="$1" TASK_PLAN_BASE="$pg_base" python3 -c "
import json, os
print(json.dumps({'task_id': os.environ['TASK_PLAN_ID'], 'status': 'ERROR',
  'error': os.environ['TASK_PLAN_MSG'], 'exit_code': 1}))"
    else
      echo "❌ ERROR: $1" >&2
    fi
    return 1
  }

  # Base resoluble (nunca aceptar salida parcial de un comando fallido).
  if ! git rev-parse --verify "${pg_base}^{commit}" >/dev/null 2>&1; then
    _plan_gate_fail "Base no resoluble para el gate plan-en-base: $pg_base" || return 1
    return 1
  fi

  pg_sprint_base="$(basename "$pg_sprint_rel" .md)"
  pg_research_rel="docs/sprints/${pg_sprint_base}-research.md"
  pg_task_rel=".agents/tasks/task-${pg_task_id}.md"
  git cat-file -e "${pg_base}:${pg_task_rel}" 2>/dev/null \
    || pg_task_rel=".agents/tasks/task-${pg_task_id#T-}.md"
  PLAN_GATE_TASK_REL="$pg_task_rel"

  local pg_required
  for pg_required in "$pg_task_rel" "$pg_research_rel"; do
    if ! git cat-file -e "${pg_base}:${pg_required}" 2>/dev/null; then
      _plan_gate_fail "el plan no está en la rama base: falta $pg_required en $pg_base. Materializa y mergea la planificación antes de despachar workers, o usa --force-adhoc asumiendo el riesgo explícitamente." || return 1
      return 1
    fi
  done

  # Sprint leído de la base: las dependencias deben estar ✅ ahí, no en el
  # working tree (un worker no puede auto-aprobar su dependencia editando
  # el sprint local).
  pg_sprint_txt="$(git show "${pg_base}:${pg_sprint_rel}" 2>/dev/null || true)"
  if [ -z "$pg_sprint_txt" ]; then
    _plan_gate_fail "Sprint no presente en la base: falta $pg_sprint_rel en $pg_base" || return 1
    return 1
  fi

  local pg_deps
  pg_deps="$(git show "${pg_base}:${pg_task_rel}" 2>/dev/null \
    | grep -iE '^- \*\*Dependencias\*\*:' | grep -oE 'T-[0-9]+' | sort -u || true)"
  for pg_dep in $pg_deps; do
    [ "$pg_dep" = "$pg_task_id" ] && continue
    if ! printf '%s\n' "$pg_sprint_txt" | grep -qE "^\|[[:space:]]*(\*\*)?${pg_dep}(\*\*)?[[:space:]].*✅"; then
      _plan_gate_fail "dependencia $pg_dep de $pg_task_id no está cerrada (✅) en $pg_sprint_rel de la base $pg_base. Despacho abortado." || return 1
      return 1
    fi
  done
  return 0
}

# plan_gate_find_sprint_rel <repo_root> [base_ref]
#   Con base: el sprint activo según la BASE (lista vía git ls-tree), no el
#   working tree. Sin base: lista local (compat); el gate en sí siempre
#   relee de la base y falla si el sprint no está ahí.
plan_gate_find_sprint_rel() {
  local pg_root="$1" pg_base="${2:-}"
  if [ -n "$pg_base" ] && git rev-parse --verify "${pg_base}^{commit}" >/dev/null 2>&1; then
    git ls-tree --name-only "${pg_base}:docs/sprints" 2>/dev/null \
      | grep -E '^sprint-[0-9][0-9]*\.md$' \
      | grep -v -E 'research|_archived|report|trial|demo' \
      | sort -V | tail -1 \
      | sed 's|^|docs/sprints/|' || true
  elif [ -d "$pg_root/docs/sprints" ]; then
    local pg_hit
    pg_hit=$(find "$pg_root/docs/sprints" -maxdepth 1 -name "sprint-[0-9][0-9]*.md" \
      | grep -v -E "research|_archived|report|trial|demo" | sort -V | tail -1 || true)
    [ -n "$pg_hit" ] && printf 'docs/sprints/%s\n' "$(basename "$pg_hit")"
  fi
}
