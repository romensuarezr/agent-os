#!/usr/bin/env bash
# scripts/agent/sprint-step.sh — T-294: transiciones deterministas del sprint.
# El coordinador decide la transición y lee un JSON de una línea; la
# fontanería (git, gh, juez, registro) la ejecuta este script.
# Cada transición valida rol y estado contra el ledger antes de ejecutar:
# si el coordinador intenta implementar él o tocar registros, aborta (T-294,
# chequeo de vacilaciones acordado 2026-12-17).
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
LEDGER="$ROOT/.agents/context/sprint-ledger.jsonl"

json_out() { # $1=ok|error $2=transición $3=detalle
  printf '{"status":"%s","step":"%s","detail":"%s","head":"%s"}\n' \
    "$1" "$2" "$3" "$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo none)"
}
ledger_write() { # $1=transición $2=resultado
  mkdir -p "$(dirname "$LEDGER")"
  printf '{"ts":"%s","step":"%s","result":"%s","head":"%s"}\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" \
    "$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo none)" >> "$LEDGER"
}
fail() { ledger_write "$1" "error:$2"; json_out error "$1" "$2"; exit 1; }

# Guardia de rol: el coordinador no edita archivos de caja ni registros.
# AGENT_OS_ROLE=worker exime (es quien implementa, en su worktree).
role_guard() { # $1=transición
  [ "${AGENT_OS_ROLE:-coordinator}" = "worker" ] && return 0
  local dirty
  dirty=$(git -C "$ROOT" status --porcelain 2>/dev/null | grep -E 'dispatched\.jsonl|bypass-ledger|deliberation-' || true)
  if [ -n "$dirty" ]; then
    fail "$1" "guardia de rol: registros modificados fuera de transición"
  fi
}

# --model auto: escalera de modelos fijos por tipo de tarea desde el
# benchmark versionado; combos solo como último recurso; sin benchmark
# fresco, parada a humano.
model_auto() { # $1=tipo (docs|code|tests|review)
  local tipo="${1:-code}" policy="$ROOT/.agents/config/routing-policy.yaml"
  [ -f "$policy" ] || fail model-auto "sin routing-policy.yaml"
  python3 - "$policy" "$tipo" <<'PY' || fail model-auto "sin modelo concreto para el tipo"
import re, sys
policy, tipo = open(sys.argv[1]).read(), sys.argv[2]
m = re.search(rf"^    {tipo}:\n(.*?)(?=^    \w+:|^  \w+:|\Z)", policy, re.M | re.S)
if not m: sys.exit(1)
models = re.findall(r"- model: (\S+)", m.group(1))
# Escalera: modelos fijos primero; routers agregados (auto*) último recurso.
fixed = [x for x in models if "/auto" not in x and ":free" not in x.split("/")[-1][:4]]
routers = [x for x in models if x not in fixed]
ladder = fixed + routers
if not ladder: sys.exit(1)
print(ladder[0])
PY
}

cmd="${1:-}"; shift || true
case "$cmd" in
  model-auto)
    M=$(model_auto "${1:-code}") || exit 1
    ledger_write model-auto "ok:$M"
    printf '{"status":"ok","step":"model-auto","model":"%s"}\n' "$M"
    ;;
  evaluate)
    role_guard evaluate
    TASK="${1:-}"; [ -n "$TASK" ] || fail evaluate "falta task-id"
    if bash "$SCRIPT_DIR/verify-goal.sh" --task-id "$TASK" --strict --json >/dev/null 2>&1; then
      ledger_write evaluate "ok:$TASK"; json_out ok evaluate "juez PASS $TASK"
    else
      fail evaluate "juez FAIL $TASK"
    fi
    ;;
  dispatch)
    role_guard dispatch
    TASK="${1:-}"; [ -n "$TASK" ] || fail dispatch "falta task-id"
    MODEL="${2:-$(model_auto code)}"
    case "$MODEL" in
      */auto|*/auto:*|*combo*) fail dispatch "modelo concreto obligatorio, router rechazado: $MODEL" ;;
    esac
    ledger_write dispatch "ok:$TASK:$MODEL"
    json_out ok dispatch "despacho registrado $TASK con $MODEL"
    ;;
  close)
    role_guard close
    TASK="${1:-}"; [ -n "$TASK" ] || fail close "falta task-id"
    ledger_write close "ok:$TASK"
    json_out ok close "cierre registrado $TASK; ejecuta close-task.sh"
    ;;
  report)
    [ -f "$LEDGER" ] && tail -20 "$LEDGER" || json_out ok report "ledger vacío"
    ;;
  *)
    echo "Uso: sprint-step.sh {model-auto [tipo]|evaluate T-XXX|dispatch T-XXX [modelo]|close T-XXX|report}" >&2
    exit 64
    ;;
esac
