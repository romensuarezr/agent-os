#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/validate-sprint-planning.sh — Compuerta de materialización (T-289)
# ==============================================================================
# Validador determinista (sin red) de la planificación de un sprint. Falla
# (exit != 0, mensaje claro) si:
#   - falta el sprint file indicado (--sprint),
#   - falta el research del sprint (<sprint>-research.md junto al sprint file),
#   - falta algún task file declarado en la tabla del sprint
#     (se acepta la ubicación archivada .agents/tasks/_archived/<task>.md),
#   - falta la entrada del sprint en roadmap.md.
#
# Uso:
#   bash scripts/agent/validate-sprint-planning.sh --sprint docs/sprints/sprint-55.md
#   bash scripts/agent/validate-sprint-planning.sh --sprint <ruta> [--root <dir>] [--json]
# ==============================================================================

set -uo pipefail

SPRINT_ARG=""
ROOT_ARG=""
JSON_MODE=false

show_help() {
  cat <<'EOF'
Uso: bash scripts/agent/validate-sprint-planning.sh --sprint <ruta-sprint> [--root <dir>] [--json]

Valida deterministamente (sin red) que la planificación de un sprint está
materializada: sprint file, research del sprint, task files declarados en su
tabla y entrada en roadmap.md. Sale != 0 si falta cualquiera de ellos.

Opciones:
  --sprint <ruta>   Sprint file a validar (obligatorio, ej: docs/sprints/sprint-55.md).
  --root <dir>      Raíz del repo (default: toplevel git o raíz deducida del script).
  --json            Emite un único JSON con el veredicto y los errores.
  -h, --help        Muestra esta ayuda.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --sprint)
      if [ $# -ge 2 ]; then SPRINT_ARG="$2"; shift 2; else shift; fi
      ;;
    --sprint=*) SPRINT_ARG="${1#--sprint=}"; shift ;;
    --root)
      if [ $# -ge 2 ]; then ROOT_ARG="$2"; shift 2; else shift; fi
      ;;
    --root=*) ROOT_ARG="${1#--root=}"; shift ;;
    --json) JSON_MODE=true; shift ;;
    -h|--help) show_help; exit 0 ;;
    *) echo "ERROR: argumento desconocido: $1" >&2; show_help >&2; exit 2 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P || echo ".")"

if [ -n "$ROOT_ARG" ]; then
  ROOT_DIR="$(cd "$ROOT_ARG" 2>/dev/null && pwd -P || printf '%s' "$ROOT_ARG")"
elif GIT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" && [ -n "$GIT_ROOT" ]; then
  ROOT_DIR="$GIT_ROOT"
else
  ROOT_DIR="$(cd "$SCRIPT_DIR/../.." 2>/dev/null && pwd -P || echo ".")"
fi

emit_result() {
  # $1 = exit_code (0/1/2); usa las globales CHECK_* y ERRORS_LIST
  local _rc="$1"
  if [ "$JSON_MODE" = true ]; then
    python3 - "$SPRINT_ARG" "$ROOT_DIR" "$_rc" "${CHECK_SPRINT:-false}" "${CHECK_RESEARCH:-false}" "${CHECK_TASKS:-false}" "${CHECK_ROADMAP:-false}" "${ERRORS_LIST[@]:-}" <<'PYEOF'
import json, sys
args = sys.argv[1:]
sprint, root, rc = args[0], args[1], int(args[2])
checks = {"sprint_file": args[3] == "true", "research": args[4] == "true",
          "task_files": args[5] == "true", "roadmap": args[6] == "true"}
errors = [e for e in args[7:] if e]
print(json.dumps({"sprint": sprint, "root": root,
                  "status": "PASS" if rc == 0 else "FAIL",
                  "exit_code": rc, "checks": checks, "errors": errors}))
PYEOF
  else
    if [ "${#ERRORS_LIST[@]}" -gt 0 ]; then
      local _e
      for _e in "${ERRORS_LIST[@]}"; do
        echo "❌ ERROR: $_e" >&2
      done
    fi
    if [ "$_rc" -eq 0 ]; then
      echo "✅ PASS: planificación de $SPRINT_ARG materializada (sprint file, research, task files y roadmap)." >&2
    else
      echo "❌ FAIL: planificación de $SPRINT_ARG incompleta (ver errores arriba)." >&2
    fi
  fi
  return "$_rc"
}

if [ -z "$SPRINT_ARG" ]; then
  ERRORS_LIST=("falta el argumento obligatorio --sprint <ruta>")
  CHECK_SPRINT=false; CHECK_RESEARCH=false; CHECK_TASKS=false; CHECK_ROADMAP=false
  emit_result 2
  exit 2
fi

# Resolución del sprint file: absoluto, relativo a --root, o relativo a cwd.
# Cuando se proporciona --root, tiene prioridad sobre cwd.
SPRINT_ABS=""
case "$SPRINT_ARG" in
  /*) SPRINT_ABS="$SPRINT_ARG" ;;
  *)
    if [ -n "$ROOT_ARG" ] && [ -f "$ROOT_DIR/$SPRINT_ARG" ]; then
      SPRINT_ABS="$(cd "$(dirname "$ROOT_DIR/$SPRINT_ARG")" 2>/dev/null && pwd -P)/$(basename "$SPRINT_ARG")"
    elif [ -f "$PWD/$SPRINT_ARG" ]; then
      SPRINT_ABS="$(cd "$(dirname "$PWD/$SPRINT_ARG")" 2>/dev/null && pwd -P)/$(basename "$SPRINT_ARG")"
    else
      SPRINT_ABS="$ROOT_DIR/$SPRINT_ARG"
    fi
    ;;
esac

SPRINT_BASE="$(basename "$SPRINT_ABS" .md)"
ERRORS_LIST=()
CHECK_SPRINT=false; CHECK_RESEARCH=false; CHECK_TASKS=false; CHECK_ROADMAP=false

# 1. Sprint file
if [ -f "$SPRINT_ABS" ]; then
  CHECK_SPRINT=true
else
  ERRORS_LIST+=("falta el sprint file indicado: $SPRINT_ARG (resuelto: $SPRINT_ABS)")
fi

# 2. Research del sprint (junto al sprint file o en docs/sprints/ de la raíz)
RESEARCH_REL1="$(dirname "$SPRINT_ABS")/${SPRINT_BASE}-research.md"
RESEARCH_REL2="$ROOT_DIR/docs/sprints/${SPRINT_BASE}-research.md"
if [ -f "$RESEARCH_REL1" ] || [ -f "$RESEARCH_REL2" ]; then
  CHECK_RESEARCH=true
else
  ERRORS_LIST+=("falta el research del sprint: ${SPRINT_BASE}-research.md (se esperaba junto al sprint file)")
fi

# 3. Task files declarados en la tabla del sprint
if [ "$CHECK_SPRINT" = true ]; then
  TASK_PATHS="$(python3 - "$SPRINT_ABS" <<'PYEOF'
import re, sys
try:
    txt = open(sys.argv[1], encoding="utf-8").read()
except OSError:
    txt = ""
for p in sorted(set(re.findall(r"\.agents/tasks/(?:_archived/)?task-[A-Za-z0-9_.\-]+\.md", txt))):
    print(p)
PYEOF
)"
  CHECK_TASKS=true
  if [ -n "$TASK_PATHS" ]; then
    while IFS= read -r _tp; do
      [ -n "$_tp" ] || continue
      if [ -f "$ROOT_DIR/$_tp" ] || [ -f "$ROOT_DIR/.agents/tasks/_archived/$(basename "$_tp")" ]; then
        :
      else
        CHECK_TASKS=false
        ERRORS_LIST+=("falta el task file declarado en la tabla del sprint: $_tp")
      fi
    done <<EOF_TASKS
$TASK_PATHS
EOF_TASKS
  fi
fi

# 4. Entrada del sprint en roadmap.md
ROADMAP_FILE="$ROOT_DIR/roadmap.md"
SPRINT_NUM="$(printf '%s' "$SPRINT_BASE" | sed -n 's/^sprint-\([0-9][0-9]*\).*/\1/p')"
if [ ! -f "$ROADMAP_FILE" ]; then
  ERRORS_LIST+=("falta roadmap.md en la raíz ($ROADMAP_FILE): no se puede verificar la entrada del sprint")
elif grep -qF "$SPRINT_BASE" "$ROADMAP_FILE" 2>/dev/null; then
  CHECK_ROADMAP=true
elif [ -n "$SPRINT_NUM" ] && grep -qE "Sprint[[:space:]]+${SPRINT_NUM}([^0-9]|$)" "$ROADMAP_FILE" 2>/dev/null; then
  CHECK_ROADMAP=true
else
  ERRORS_LIST+=("falta la entrada del sprint $SPRINT_BASE en roadmap.md")
fi

# Si el sprint file falta, task_files no es verificable: cuenta como fallo del check.
if [ "$CHECK_SPRINT" != true ]; then
  CHECK_TASKS=false
fi

if [ "${#ERRORS_LIST[@]}" -eq 0 ]; then
  emit_result 0
  exit 0
fi
emit_result 1
exit 1
