#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/lib/log-bypass.sh — Registro vinculante de bypasses (T-289)
# ==============================================================================
# Fuente única para asentar cualquier bypass/override declarado en el ledger
# `.agents/context/bypass-ledger.jsonl` (una línea JSON compacta por entrada).
#
# Uso (source, no ejecutable por diseño):
#   source scripts/agent/lib/log-bypass.sh
#   BYPASS_ID="$(log_bypass --id <id> --task <T-XXX> --source <src> \
#     --reason "<motivo obligatorio>" [--description <txt>] [--operator <op>] \
#     [--commit <sha>] [--notes <txt>])"
#
# Contrato:
#   - Al hacer `source` este fichero NO ejecuta nada: solo define la función.
#   - Ruta del ledger: ${BYPASS_LEDGER_FILE:-<root>/.agents/context/bypass-ledger.jsonl}
#     (<root> = raíz del repo al que pertenece esta librería).
#   - Crea el directorio del ledger si falta.
#   - --id, --task, --source y --reason (no vacío tras trim) son obligatorios:
#     si falta alguno, devuelve != 0 SIN escribir nada.
#   - En éxito imprime por stdout únicamente el bypass_id (para el caller).
#   - Sin dependencias externas más allá de bash + python3.
# ==============================================================================

log_bypass_trim() {
  local _s="${1:-}"
  _s="${_s#"${_s%%[![:space:]]*}"}"
  _s="${_s%"${_s##*[![:space:]]}"}"
  printf '%s' "$_s"
}

log_bypass() {
  local _id="" _task="" _source="" _reason="" _description="" _operator="" _commit="" _notes=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --id) [ $# -ge 2 ] || { echo "log_bypass: --id requiere valor" >&2; return 2; }; _id="$2"; shift 2 ;;
      --id=*) _id="${1#--id=}"; shift ;;
      --task) [ $# -ge 2 ] || { echo "log_bypass: --task requiere valor" >&2; return 2; }; _task="$2"; shift 2 ;;
      --task=*) _task="${1#--task=}"; shift ;;
      --source) [ $# -ge 2 ] || { echo "log_bypass: --source requiere valor" >&2; return 2; }; _source="$2"; shift 2 ;;
      --source=*) _source="${1#--source=}"; shift ;;
      --reason) [ $# -ge 2 ] || { echo "log_bypass: --reason requiere valor" >&2; return 2; }; _reason="$2"; shift 2 ;;
      --reason=*) _reason="${1#--reason=}"; shift ;;
      --description) [ $# -ge 2 ] || { echo "log_bypass: --description requiere valor" >&2; return 2; }; _description="$2"; shift 2 ;;
      --description=*) _description="${1#--description=}"; shift ;;
      --operator) [ $# -ge 2 ] || { echo "log_bypass: --operator requiere valor" >&2; return 2; }; _operator="$2"; shift 2 ;;
      --operator=*) _operator="${1#--operator=}"; shift ;;
      --commit) [ $# -ge 2 ] || { echo "log_bypass: --commit requiere valor" >&2; return 2; }; _commit="$2"; shift 2 ;;
      --commit=*) _commit="${1#--commit=}"; shift ;;
      --notes) [ $# -ge 2 ] || { echo "log_bypass: --notes requiere valor" >&2; return 2; }; _notes="$2"; shift 2 ;;
      --notes=*) _notes="${1#--notes=}"; shift ;;
      *) echo "log_bypass: flag desconocido: $1" >&2; return 2 ;;
    esac
  done

  _id="$(log_bypass_trim "$_id")"
  _task="$(log_bypass_trim "$_task")"
  _source="$(log_bypass_trim "$_source")"
  _reason="$(log_bypass_trim "$_reason")"

  if [ -z "$_id" ] || [ -z "$_task" ] || [ -z "$_source" ] || [ -z "$_reason" ]; then
    echo "log_bypass: --id, --task, --source y --reason (no vacío) son obligatorios; no se escribe el ledger" >&2
    return 1
  fi

  local _ledger="${BYPASS_LEDGER_FILE:-}"
  if [ -z "$_ledger" ]; then
    local _lib_dir _lib_root
    _lib_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)" || _lib_dir="."
    _lib_root="$(cd "$_lib_dir/../../.." 2>/dev/null && pwd -P)" || _lib_root="."
    _ledger="$_lib_root/.agents/context/bypass-ledger.jsonl"
  fi

  BYPASS_ID="$_id" BYPASS_TASK="$_task" BYPASS_SOURCE="$_source" BYPASS_REASON="$_reason" \
  BYPASS_DESCRIPTION="$_description" BYPASS_OPERATOR="$_operator" BYPASS_COMMIT="$_commit" \
  BYPASS_NOTES="$_notes" BYPASS_LEDGER_PATH="$_ledger" python3 - <<'PYEOF'
import json, os, sys
from datetime import datetime, timezone

ledger = os.environ["BYPASS_LEDGER_PATH"]
entry = {
    "bypass_id": os.environ.get("BYPASS_ID", ""),
    "task_id": os.environ.get("BYPASS_TASK", ""),
    "description": os.environ.get("BYPASS_DESCRIPTION", ""),
    "timestamp": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "source": os.environ.get("BYPASS_SOURCE", ""),
    "operator": os.environ.get("BYPASS_OPERATOR", ""),
    "commit": os.environ.get("BYPASS_COMMIT", ""),
    "reason": os.environ.get("BYPASS_REASON", ""),
    "notes": os.environ.get("BYPASS_NOTES", ""),
}
try:
    parent = os.path.dirname(os.path.abspath(ledger))
    os.makedirs(parent, exist_ok=True)
    with open(ledger, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, separators=(",", ":")) + "\n")
except OSError as exc:
    print(f"log_bypass: no se pudo escribir el ledger: {exc}", file=sys.stderr)
    sys.exit(1)
print(entry["bypass_id"])
PYEOF
}

# Solo al ejecutarse directamente (no al hacer source) se invoca la función.
if [ "${BASH_SOURCE[0]:-}" = "${0:-}" ]; then
  log_bypass "$@"
  exit $?
fi
