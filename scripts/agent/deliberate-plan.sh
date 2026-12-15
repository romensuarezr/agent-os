#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/deliberate-plan.sh — Motor determinista de arbitraje Coder-Reviewer
# ==============================================================================
# Ejecuta la deliberación cruzada entre el Coder local y el Revisor ($0)
# para auditar el plan contra la realidad del repositorio antes de la aprobación.
#
# Jerarquía determinista de 4 niveles (T-152):
#   1. Nivel 1 — Antigravity CLI (agy): Revisor prioritario nativo bajo wrapper de timeout
#      portátil y extracción estructurada fail-closed con delimitadores (T-152).
#   2. Nivel 2 — Orca ADE: Revisor Ejecutor supervisado con spec declarativa (T-134)
#      bajo aislamiento estricto (env -i) y presupuesto acotado (60s).
#   3. Nivel 3 — Cascada HTTP: Fallback de 3 tiers (freellmapi -> omniroute -> ollama-local)
#      con presupuesto global estricto de 5s ante fallo de transporte/timeout de CLIs.
#   4. Nivel 4 — Degradación Segura: Emisión de SIN_REVISOR ($0 tokens) si la cascada
#      HTTP falla o no hay conexión, sin bloquear el bucle de desarrollo.
#
# Principios y Guardarraíles:
#   1. Máximo 1 ronda de corrección automática (tope absoluto 2 rondas).
#      Sin consenso → ESCALADO_A_HUMANO. Nunca bucle infinito.
#   2. Timeout total en peor caso acotado por tiers deterministas.
#   3. Inventario acotado (<4KB): allowlist primero, ficheros de skills declaradas
#      y árbol estructural filtrado. Declara si hubo truncamiento.
#   4. Endpoints y agente configurables en routing-policy.yaml / fleet.yaml, nunca hardcodeados.
#   5. Verificación de Cláusula de Skills: detecta skills declaradas no aplicadas.
#   6. 5 estados canónicos: CONSENSO | REVISADO_CON_CAMBIOS | ESCALADO_A_HUMANO | RECHAZADO | SIN_REVISOR.
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
source "$SCRIPT_DIR/lib/orca-client.sh"
if [ -f "$SCRIPT_DIR/lib/portable-timeout.sh" ] && [ "${AGENT_OS_NO_PORTABLE_TIMEOUT:-0}" != "1" ]; then
  # shellcheck source=scripts/agent/lib/portable-timeout.sh
  source "$SCRIPT_DIR/lib/portable-timeout.sh"
fi

for cmd in git curl python3 sed; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "❌ Error: Dependencia requerida '$cmd' no encontrada." >&2
    echo "💡 Guía: Instálala en tu sistema antes de continuar." >&2
    exit 1
  }
done

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

# Parámetros por defecto
PLAN_FILE=""
TASK_ID=""
OUTPUT_FILE=""
JSON_OUTPUT=false
TIMEOUT=5
ORCA_TIMEOUT=15
NO_ORCA=false
AGY_TIMEOUT=60
NO_AGY=false
MOCK_RESPONSE=""
CLI_MODEL=""
DIFF_TARGET=""

for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "deliberate-plan.sh" \
      "bash scripts/agent/deliberate-plan.sh [--plan <PATH>] [--diff <TARGET>] [--model <NAME>] [--task-id <ID>] [--output <PATH>] [--timeout <SEG>] [--orca-timeout <SEG>] [--agy-timeout <SEG>] [--no-agy] [--no-orca] [--json]" \
      "Motor determinista de arbitraje Coder-Reviewer: audita el borrador del plan en 4 niveles (Antigravity CLI -> Orca ADE -> Cascada HTTP -> SIN_REVISOR)." \
      "--plan <PATH>        Ruta al archivo borrador del plan (ej: .agents/context/plan-draft.md)." \
      "--diff <TARGET>      Audita diff post-implementación (archivo o rango git, ej: HEAD~1)." \
      "--model <NAME>       Modelo de IA para el revisor (ej: gemini-4-hydrogen-medium, claude-sonnet-4-6)." \
      "--task-id <ID>       ID de la tarea activa (ej: T-135)." \
      "--output <PATH>      Ruta de destino del veredicto estructurado (defecto: .agents/context/plan-deliberation.json)." \
      "--timeout <SEG>      Timeout para la cascada HTTP en segundos (defecto: 5s)." \
      "--orca-timeout <SEG> Timeout máximo para el worker de Orca ADE en segundos. Precedencia: flag CLI > routing-policy.yaml (60s) > centinela en script (15s)." \
      "--agy-timeout <SEG>  Timeout máximo para Antigravity CLI en segundos (defecto: 30s)." \
      "--no-agy             Omite la ejecución en Antigravity CLI (salta al siguiente nivel)." \
      "--no-orca            Omite la ejecución en Orca ADE (salta directamente a Nivel 3 / HTTP)." \
      "--mock <JSON/TEXT>   Payload simulado exclusivo para pruebas automatizadas. Exige AGENT_OS_TEST_MODE=1 (T-287); sin él, fallo inmediato." \
      "--json               Emite el resultado final como JSON estructurado por stdout." \
      "AGENT_OS_TEST_MODE=1 (Variable de entorno) Modo de test registrado: único contexto que honra --mock y los overrides *_BIN_OVERRIDE/*_MODEL_OVERRIDE (T-287)." \
      "AGY_ALLOW_DIRTY=1    (Variable de entorno) Omite centinela PRE solo para tests/dev. Nunca en producción." \
      "ejemplo: bash scripts/agent/deliberate-plan.sh --plan .agents/context/plan-draft.md --task-id T-135 --json"
  fi
done

while [[ $# -gt 0 ]]; do
  case "$1" in
    --plan) PLAN_FILE="$2"; shift 2 ;;
    --task-id) TASK_ID="$2"; shift 2 ;;
    --output) OUTPUT_FILE="$2"; shift 2 ;;
    --timeout) TIMEOUT="$2"; shift 2 ;;
    --orca-timeout) ORCA_TIMEOUT="$2"; shift 2 ;;
    --agy-timeout) AGY_TIMEOUT="$2"; shift 2 ;;
    --model) CLI_MODEL="$2"; shift 2 ;;
    --diff)
      if [[ $# -gt 1 && ! "$2" =~ ^-- ]]; then
        DIFF_TARGET="$2"
        shift 2
      else
        DIFF_TARGET="HEAD~1"
        shift 1
      fi
      ;;
    --no-agy) NO_AGY=true; shift ;;
    --no-orca) NO_ORCA=true; shift ;;
    --mock) MOCK_RESPONSE="$2"; shift 2 ;;
    --json) JSON_OUTPUT=true; shift ;;
    *) echo "❌ Argumento desconocido: $1" >&2; exit 64 ;;
  esac
done

# ==============================================================================
# GUARDA T-287: mocks y overrides SOLO en test-mode registrado
# ==============================================================================
# --mock y las inyecciones de binario/modelo (AGY_BIN_OVERRIDE,
# ORCA_BIN_OVERRIDE, AGY_MODEL_OVERRIDE, AGY_MOCK_PROBE) permiten fabricar un
# veredicto CONSENSO sin revisor real: fuera de AGENT_OS_TEST_MODE=1 se
# rechazan de inmediato (exit 1, sin emitir veredicto). Los modos *_CERT_MODE=1
# preexistentes (flags explícitos de la suite de certificación agy/orca en
# validate-control-plane.sh) cuentan como test-mode solo para *_BIN_OVERRIDE
# y los knobs de certificación
# (AGY_ALLOW_DIRTY / AGENT_OS_NO_PORTABLE_TIMEOUT) que usa la suite de
# validación; --mock, AGY_MODEL_OVERRIDE y AGY_MOCK_PROBE exigen siempre
# AGENT_OS_TEST_MODE=1. El comportamiento normal sin mock no cambia.
_agent_os_test_mode() { [ "${AGENT_OS_TEST_MODE:-}" = "1" ]; }
_agent_os_cert_mode() { [ "${AGY_CERT_MODE:-}" = "1" ] || [ "${ORCA_CERT_MODE:-}" = "1" ]; }
_reject_unregistered_override() {
  echo "❌ Error (T-287): $1 requiere el modo de test registrado AGENT_OS_TEST_MODE=1." >&2
  echo "💡 Guía: Declara AGENT_OS_TEST_MODE=1 solo en tests deterministas locales; nunca uses mocks ni overrides para autoaprobar en producción." >&2
  exit 1
}
if [ -n "$MOCK_RESPONSE" ] && ! _agent_os_test_mode; then
  _reject_unregistered_override "--mock"
fi
if [ -n "${AGY_MODEL_OVERRIDE:-}" ] && ! _agent_os_test_mode; then
  _reject_unregistered_override "AGY_MODEL_OVERRIDE"
fi
if [ -n "${AGY_MOCK_PROBE:-}" ] && ! _agent_os_test_mode; then
  _reject_unregistered_override "AGY_MOCK_PROBE"
fi
if [ -n "${AGY_BIN_OVERRIDE:-}" ] && ! _agent_os_test_mode && ! _agent_os_cert_mode; then
  _reject_unregistered_override "AGY_BIN_OVERRIDE"
fi
if [ -n "${ORCA_BIN_OVERRIDE:-}" ] && ! _agent_os_test_mode && ! _agent_os_cert_mode; then
  _reject_unregistered_override "ORCA_BIN_OVERRIDE"
fi
if [ "${AGY_ALLOW_DIRTY:-0}" = "1" ] && ! _agent_os_test_mode && ! _agent_os_cert_mode; then
  _reject_unregistered_override "AGY_ALLOW_DIRTY=1"
fi
if [ "${AGENT_OS_NO_PORTABLE_TIMEOUT:-0}" = "1" ] && ! _agent_os_test_mode && ! _agent_os_cert_mode; then
  _reject_unregistered_override "AGENT_OS_NO_PORTABLE_TIMEOUT=1"
fi

[ -n "$TASK_ID" ] || TASK_ID="T-UNKNOWN"
if [ "$TASK_ID" != "T-UNKNOWN" ] && [[ ! "$TASK_ID" =~ ^T- ]]; then
  TASK_ID="T-${TASK_ID}"
fi

# Resolución de plan (T-143, T-238, T-244): --plan explícito manda siempre.
# Si no se pasó --plan:
#   1. En modo --diff con TASK_ID, buscar el task file correspondiente (activo o archivado).
#   2. Si existe plan-draft-${TASK_ID}.md, se usa.
#   3. plan-draft.md solo se usa si contiene el TASK_ID activo o TASK_ID es T-UNKNOWN (evita contaminación).
#   4. Fallback al task file correspondiente si no hay borrador.
if [ -z "$PLAN_FILE" ]; then
  if [ -n "$DIFF_TARGET" ] && [ "$TASK_ID" != "T-UNKNOWN" ]; then
    TASK_NUM="${TASK_ID#T-}"
    for cand in \
      "$ROOT_DIR/.agents/tasks/task-${TASK_NUM}.md" \
      "$ROOT_DIR/.agents/tasks/task-${TASK_ID}.md" \
      "$ROOT_DIR/.agents/tasks/_archived/task-${TASK_NUM}.md" \
      "$ROOT_DIR/.agents/tasks/_archived/task-${TASK_ID}.md"; do
      if [ -f "$cand" ]; then
        PLAN_FILE="$cand"
        break
      fi
    done
  fi

  if [ -z "$PLAN_FILE" ] && [ "$TASK_ID" != "T-UNKNOWN" ] && [ -f "$ROOT_DIR/.agents/context/plan-draft-${TASK_ID}.md" ]; then
    PLAN_FILE="$ROOT_DIR/.agents/context/plan-draft-${TASK_ID}.md"
  fi

  if [ -z "$PLAN_FILE" ] && [ -f "$ROOT_DIR/.agents/context/plan-draft.md" ]; then
    if [ "$TASK_ID" = "T-UNKNOWN" ] || grep -q -i "$TASK_ID" "$ROOT_DIR/.agents/context/plan-draft.md" 2>/dev/null; then
      PLAN_FILE="$ROOT_DIR/.agents/context/plan-draft.md"
    fi
  fi

  if [ -z "$PLAN_FILE" ] && [ "$TASK_ID" != "T-UNKNOWN" ]; then
    TASK_NUM="${TASK_ID#T-}"
    for cand in \
      "$ROOT_DIR/.agents/tasks/task-${TASK_NUM}.md" \
      "$ROOT_DIR/.agents/tasks/task-${TASK_ID}.md" \
      "$ROOT_DIR/.agents/tasks/_archived/task-${TASK_NUM}.md" \
      "$ROOT_DIR/.agents/tasks/_archived/task-${TASK_ID}.md"; do
      if [ -f "$cand" ]; then
        PLAN_FILE="$cand"
        break
      fi
    done
  fi
fi

if [ -z "$PLAN_FILE" ]; then
  echo "❌ Error: Argumento --plan <PATH> es obligatorio o debe existir borrador en .agents/context/." >&2
  exit 64
fi

if [ ! -f "$PLAN_FILE" ]; then
  echo "❌ Error: El archivo de plan especificado no existe: $PLAN_FILE" >&2
  exit 1
fi

# ==============================================================================
# VALIDACIÓN MECÁNICA FAIL-CLOSED DE SKILLS DECLARADAS (Task-149)
# ==============================================================================
validate_declared_skills() {
  AGENT_OS_PLAN_FILE="$PLAN_FILE" AGENT_OS_ROOT="${AGENT_OS_ROOT:-$ROOT_DIR}" python3 -c '
import os, sys, re

root = os.environ.get("AGENT_OS_ROOT", "")
plan_file = os.environ.get("AGENT_OS_PLAN_FILE", "")
skills_dir = os.path.join(root, ".agents", "skills")

if not os.path.isabs(plan_file):
    plan_file = os.path.abspath(plan_file)

if not os.path.isfile(plan_file):
    sys.exit(0)

try:
    with open(plan_file, "r", encoding="utf-8") as f:
        lines = f.readlines()
except Exception as e:
    sys.stderr.write(f"❌ Error leyendo archivo de plan: {e}\n")
    sys.exit(1)

heading_pattern = re.compile(
    r"^#{1,4}\s+(?:[0-9]+[.)]\s+)?(?:🧠\s*)?(?:Cl[aá]usula\s+de\s+Skills|Skills\s+Relevantes|SKILLS\s+APLICADAS|Skills\s+Declaradas|Skills)(?:\s*\(.*\))?\s*$",
    re.IGNORECASE
)

in_skills = False
declared = []
for line in lines:
    if heading_pattern.match(line.strip()):
        in_skills = True
        continue
    if in_skills:
        if re.match(r"^#{1,3}\s+", line):
            break
        if re.search(r"\b(no\s+aplica|ninguna|n/a)\b", line, re.IGNORECASE):
            continue
        m = re.match(r"^\s*[-*](?:\s+\[[ xX]\])?\s+`?([a-zA-Z0-9_-]+)`?(?:\s*:|\s*$|\s+)", line)
        if m:
            cand = m.group(1).strip("` ")
            if not re.search(r"[a-zA-Z0-9]", cand):
                continue
            if cand.lower() in ["no", "ninguna", "n/a", "none", "true", "false"]:
                continue
            if cand not in declared:
                declared.append(cand)

missing = []
for skill in declared:
    s_dir = os.path.join(skills_dir, skill)
    s_md = os.path.join(s_dir, "SKILL.md")
    if not (os.path.isdir(s_dir) and os.path.isfile(s_md)):
        missing.append(skill)

if missing:
    for m in missing:
        sys.stderr.write(f"❌ ERROR: Skill declarada no existe en .agents/skills/: {m}\n")
    sys.exit(1)
'
}

validate_declared_skills

# Resolución canónica de archivo de veredicto (T-143):
# Si no se especificó --output:
#   - Si hay TASK_ID válido, default canónico: .agents/context/deliberation-${TASK_ID}.json
#   - Si TASK_ID es T-UNKNOWN, default fallback: .agents/context/plan-deliberation.json
if [ -z "$OUTPUT_FILE" ]; then
  if [ "$TASK_ID" != "T-UNKNOWN" ]; then
    OUTPUT_FILE="$ROOT_DIR/.agents/context/deliberation-${TASK_ID}.json"
  else
    OUTPUT_FILE="$ROOT_DIR/.agents/context/plan-deliberation.json"
  fi
fi

# ==============================================================================
# GESTIÓN Y RECOLECCIÓN DETERMINISTA DE TERMINALES (Task-144)
# ==============================================================================
REAPER_LIB="$SCRIPT_DIR/lib/terminal-reaper.sh"
if [ -f "$REAPER_LIB" ]; then
  # shellcheck source=scripts/agent/lib/terminal-reaper.sh
  source "$REAPER_LIB"
  reaper_init "${RUN_ID:-}"
fi

ORCA_DISPATCH_ID=""
# Delegación explícita de limpieza para unificar dueño único de liberación
cleanup_worker() {
  if [ -n "${ORCA_DISPATCH_ID:-}" ]; then
    local disp="$ORCA_DISPATCH_ID"
    ORCA_DISPATCH_ID=""
    if type reaper_reap_dispatch >/dev/null 2>&1; then
      reaper_reap_dispatch "$disp" || true
    else
      orca_cmd orchestration worker-stop --dispatch "$disp" --json >/dev/null 2>&1 || true
      orca_worker_release --dispatch "$disp" --json >/dev/null 2>&1 || true
    fi
  fi
}

# ==============================================================================
# RESOLUCIÓN Y SONDA DETERMINISTA DE ANTIGRAVITY CLI (Task-152, T-155)
# ==============================================================================
resolve_agy_bin() {
  if [ -n "${AGY_BIN_OVERRIDE:-}" ]; then
    if [ -x "$AGY_BIN_OVERRIDE" ]; then
      echo "$AGY_BIN_OVERRIDE"
      return 0
    fi
    return 1
  fi
  if command -v agy >/dev/null 2>&1; then
    command -v agy
    return 0
  fi
  if [ -x "$HOME/.local/bin/agy" ]; then
    echo "$HOME/.local/bin/agy"
    return 0
  fi
  return 1
}

# ==============================================================================
# RESOLUCIÓN Y PUNTO DE INYECCIÓN DETERMINISTA DE ORCA ADE (Task-155)
# ==============================================================================
# Precedente AGY_BIN_OVERRIDE: si ORCA_BIN_OVERRIDE está definido, precedencia estricta
# fail-fast sin fallback a sistema (no-op sin definir). Sobreescribe orca_resolve_bin
# para asegurar coherencia en el flujo de deliberate-plan.sh.
if type orca_resolve_bin >/dev/null 2>&1; then
  eval "$(declare -f orca_resolve_bin | sed 's/^orca_resolve_bin ()/_orig_orca_resolve_bin ()/')"
fi

orca_resolve_bin() {
  if [ -n "${ORCA_BIN_OVERRIDE:-}" ]; then
    if [ -x "$ORCA_BIN_OVERRIDE" ]; then
      echo "$ORCA_BIN_OVERRIDE"
      return 0
    fi
    return 1
  fi
  if type _orig_orca_resolve_bin >/dev/null 2>&1; then
    _orig_orca_resolve_bin
    return $?
  fi
  return 1
}

probe_agy_reviewer() {
  local bin
  bin="$(resolve_agy_bin 2>/dev/null)" || return 1
  if [ -n "${AGY_MOCK_PROBE:-}" ]; then
    [ "$AGY_MOCK_PROBE" = "ok" ] && return 0 || return 1
  fi
  if ! command -v portable_timeout >/dev/null 2>&1; then
    return 1
  fi
  portable_timeout 2 "$bin" --help >/dev/null 2>&1 || return 1
  return 0
}

# ==============================================================================
# 1. RESOLUCIÓN DE POLÍTICA DE ROUTING Y CASCADA DE INFERENCIA
# ==============================================================================
resolve_deliberation_config() {
  python3 -c '
import os, sys, yaml, re, json

root = os.environ.get("AGENT_OS_ROOT", "'"$ROOT_DIR"'")
routing_file = os.environ.get("AGENT_OS_ROUTING_POLICY", os.path.join(root, ".agents", "config", "routing-policy.yaml"))
fleet_file = os.environ.get("AGENT_OS_FLEET_CONFIG")
if not fleet_file:
    candidate = os.path.join(root, ".agents", "config", "fleet.yaml")
    if os.path.isfile(candidate):
        fleet_file = candidate
    else:
        user_global = os.path.expanduser("~/.agents/config/fleet.yaml")
        fleet_file = user_global if os.path.isfile(user_global) else candidate

cascade = []
endpoints_cfg = {}
http_timeout = int('"$TIMEOUT"')
orca_timeout = int('"$ORCA_TIMEOUT"')
orca_enabled = True
orca_agent = "opencode"
orca_role = "qa-judge"
agy_timeout = int('"$AGY_TIMEOUT"')
agy_enabled = True
agy_effort = "low"
agy_model = ""

if os.path.isfile(routing_file):
    try:
        with open(routing_file, "r", encoding="utf-8") as f:
            rp = yaml.safe_load(f) or {}
        endpoints_cfg = rp.get("endpoints", {})
        delib_cfg = rp.get("task_routing_matrix", {}).get("deliberation_and_review", {})
        cascade = delib_cfg.get("fallback_cascade", [])
        if not cascade:
            for key in ["primary", "secondary", "fallback"]:
                val = delib_cfg.get(key)
                if val and val not in cascade and val != "primary-reliable":
                    cascade.append(val)
        if "timeout_seconds" in delib_cfg and http_timeout == 5:
            try:
                http_timeout = int(delib_cfg["timeout_seconds"])
            except Exception:
                pass

        # Configuración declarativa de orca_revisor
        orca_cfg = delib_cfg.get("orca_revisor", {})
        if isinstance(orca_cfg, dict):
            if "enabled" in orca_cfg:
                orca_enabled = bool(orca_cfg["enabled"])
            if "agent" in orca_cfg and orca_cfg["agent"]:
                orca_agent = str(orca_cfg["agent"])
            if "role" in orca_cfg and orca_cfg["role"]:
                orca_role = str(orca_cfg["role"])
            if "timeout_seconds" in orca_cfg and orca_timeout == 15:
                try:
                    orca_timeout = int(orca_cfg["timeout_seconds"])
                except Exception:
                    pass

        # Configuración declarativa de agy_revisor (T-152, T-238)
        agy_model = ""
        preferred_model = delib_cfg.get("preferred_model")
        if preferred_model and preferred_model != "auto":
            agy_model = str(preferred_model)

        agy_cfg = delib_cfg.get("agy_revisor", {}) or delib_cfg.get("antigravity_reviewer", {})
        if isinstance(agy_cfg, dict):
            if "enabled" in agy_cfg:
                agy_enabled = bool(agy_cfg["enabled"])
            if "timeout_seconds" in agy_cfg:
                try:
                    agy_timeout = int(agy_cfg["timeout_seconds"])
                except Exception:
                    pass
            if "effort" in agy_cfg and agy_cfg["effort"]:
                agy_effort = str(agy_cfg["effort"])
            if "model" in agy_cfg and agy_cfg["model"]:
                agy_model = str(agy_cfg["model"])
    except Exception:
        pass

# Sobreescrituras de entorno para agy_revisor
if os.environ.get("AGY_REVIEWER_ENABLED") == "false" or os.environ.get("AGENT_OS_AGY_REVIEWER") == "false" or os.environ.get("ORCA_CERT_MODE") == "1":
    agy_enabled = False

# Sobreescrituras de entorno para orca_revisor
if os.environ.get("ORCA_REVISOR_ENABLED") == "false" or os.environ.get("AGENT_OS_ORCA_REVIEWER") == "false":
    orca_enabled = False

# Si se indica explícitamente una pasarela HTTP vía INFERENCE_BASE_URL:
# - Se asume bypass de agy a menos que se fuerce AGY_CERT_MODE=1
# - Se asume bypass de orca a menos que se fuerce ORCA_CERT_MODE=1 o se pase ORCA_BIN_OVERRIDE (T-155)
if os.environ.get("INFERENCE_BASE_URL"):
    if os.environ.get("AGY_CERT_MODE") != "1":
        agy_enabled = False
    if os.environ.get("ORCA_CERT_MODE") != "1" and not os.environ.get("ORCA_BIN_OVERRIDE"):
        orca_enabled = False

if "'"$NO_AGY"'" == "true":
    agy_enabled = False

if "'"$NO_ORCA"'" == "true":
    orca_enabled = False

if not cascade:
    cascade = ["freellmapi", "omniroute", "ollama-local"]

fleet_cfg = {}
if os.path.isfile(fleet_file):
    try:
        with open(fleet_file, "r", encoding="utf-8") as f:
            fleet_cfg = yaml.safe_load(f) or {}
    except Exception:
        pass

gw_fleet = fleet_cfg.get("inference_gateways", {})

def expand_env(val):
    if not val:
        return ""
    def repl(m):
        var = m.group(1)
        dflt = m.group(2) if m.group(2) is not None else ""
        return os.environ.get(var, dflt)
    return re.sub(r"\$\{([A-Za-z_][A-Za-z0-9_]*)(?::-([^}]*))?\}", repl, str(val))

resolved_tiers = []
override_url = os.environ.get("INFERENCE_BASE_URL", "").strip()
override_key = os.environ.get("INFERENCE_API_KEY", "").strip() or "freeapi"

for idx, name in enumerate(cascade):
    base_url = ""
    api_key = ""

    if idx == 0 and override_url:
        base_url = override_url
        api_key = override_key
    else:
        if name in gw_fleet:
            gw_info = gw_fleet[name]
            base_url = expand_env(gw_info.get("base_url", ""))
            env_key_var = gw_info.get("env_var", "")
            if env_key_var:
                api_key = os.environ.get(env_key_var, "")

        if not base_url:
            ep = endpoints_cfg.get(name, {})
            base_url = expand_env(ep.get("base_url", ""))

        if not base_url:
            if name == "freellmapi":
                base_url = os.environ.get("FREELLMAPI_URL", "http://localhost:3001/v1")
                api_key = os.environ.get("FREELLMAPI_API_KEY", "freeapi")
            elif name == "omniroute":
                base_url = os.environ.get("TABBY_URL", "http://localhost:20128/v1")
                api_key = os.environ.get("TABBY_API_KEY", "omniroute")
            elif name == "ollama-local":
                base_url = os.environ.get("OLLAMA_URL", "http://127.0.0.1:11434/v1")
                api_key = "ollama"

    if base_url and not any(t["url"] == base_url for t in resolved_tiers):
        resolved_tiers.append({"name": name, "url": base_url, "key": api_key or "freeapi"})

out = {
    "http_timeout": http_timeout,
    "orca_timeout": orca_timeout,
    "orca_enabled": orca_enabled,
    "orca_agent": orca_agent,
    "orca_role": orca_role,
    "agy_timeout": agy_timeout,
    "agy_enabled": agy_enabled,
    "agy_effort": agy_effort,
    "agy_model": agy_model,
    "tiers": resolved_tiers
}
print(json.dumps(out))
'
}

CONFIG_DATA=$(resolve_deliberation_config)
AGY_ENABLED=$(python3 -c 'import json, sys; print("true" if json.loads(sys.argv[1]).get("agy_enabled", True) else "false")' "$CONFIG_DATA" 2>/dev/null || echo "true")
AGY_TIMEOUT=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("agy_timeout", 60))' "$CONFIG_DATA" 2>/dev/null || echo 60)
AGY_EFFORT=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("agy_effort", "medium"))' "$CONFIG_DATA" 2>/dev/null || echo "medium")
AGY_MODEL_CFG=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("agy_model", ""))' "$CONFIG_DATA" 2>/dev/null || echo "")
AGY_MODEL="${CLI_MODEL:-${AGY_MODEL_OVERRIDE:-${AGY_MODEL_CFG:-gemini-4-hydrogen-medium}}}"
ORCA_ENABLED=$(python3 -c 'import json, sys; print("true" if json.loads(sys.argv[1]).get("orca_enabled", False) else "false")' "$CONFIG_DATA" 2>/dev/null || echo "false")
ORCA_AGENT=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("orca_agent", "opencode"))' "$CONFIG_DATA" 2>/dev/null || echo "opencode")
ORCA_ROLE=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("orca_role", "qa-judge"))' "$CONFIG_DATA" 2>/dev/null || echo "qa-judge")
ORCA_TIMEOUT=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("orca_timeout", 15))' "$CONFIG_DATA" 2>/dev/null || echo 15)
HTTP_TIMEOUT=$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("http_timeout", 5))' "$CONFIG_DATA" 2>/dev/null || echo 5)
NUM_TIERS=$(python3 -c 'import json, sys; print(len(json.loads(sys.argv[1]).get("tiers", [])))' "$CONFIG_DATA" 2>/dev/null || echo 0)

# ==============================================================================
# 2. RECOPILACIÓN Y ACOTE DE INVENTARIO (<4KB)
# ==============================================================================
build_scoped_inventory() {
  python3 -c '
import os, subprocess, json, sys

root = "'"$ROOT_DIR"'"
plan_path = "'"$PLAN_FILE"'"
max_bytes = 3800  # Margen de seguridad <4KB

inv = {
    "git_tracked_configs": [],
    "git_tracked_scripts": [],
    "allowlist_files": [],
    "declared_skills": [],
    "truncated": False
}

try:
    with open(plan_path, "r", encoding="utf-8") as f:
        content = f.read()
    for line in content.splitlines():
        line = line.strip()
        if line.startswith("- ") and any(ext in line for ext in [".sh", ".md", ".yaml", ".yml", ".json", ".py", ".ts", ".js"]):
            parts = line[2:].split()[0].strip()
            if "/" in parts or "." in parts:
                inv["allowlist_files"].append(parts)
except Exception:
    pass

try:
    cmd = ["git", "ls-files", "scripts/", ".agents/", "templates/"]
    out = subprocess.check_output(cmd, cwd=root, text=True, stderr=subprocess.DEVNULL)
    for p in out.splitlines():
        if p.startswith("scripts/"):
            inv["git_tracked_scripts"].append(p)
        elif p.startswith(".agents/config/") or p.startswith(".agents/rules/") or p.startswith(".agents/profiles/"):
            inv["git_tracked_configs"].append(p)
except Exception:
    pass

try:
    skill_dirs = [d for d in os.listdir(os.path.join(root, ".agents/skills")) if os.path.isdir(os.path.join(root, ".agents/skills", d))]
    inv["declared_skills"] = skill_dirs
except Exception:
    pass

encoded = json.dumps(inv, indent=2)
if len(encoded.encode("utf-8")) > max_bytes:
    inv["git_tracked_scripts"] = inv["git_tracked_scripts"][:15]
    inv["git_tracked_configs"] = inv["git_tracked_configs"][:15]
    inv["truncated"] = True
    encoded = json.dumps(inv, indent=2)

print(encoded)
'
}

INVENTORY_PAYLOAD=$(build_scoped_inventory)
PLAN_CONTENT=$(cat "$PLAN_FILE")

# ==============================================================================
# 3. LLAMADA HTTP (NIVEL 2 — FALLBACK DE CASCADA)
# ==============================================================================
call_http_cascade() {
  local prompt_content="$1"

  if [ -n "$MOCK_RESPONSE" ]; then
    echo "$MOCK_RESPONSE"
    return 0
  fi

  local req_body
  req_body=$(python3 -c '
import json, sys
prompt = sys.stdin.read()
body = {
    "model": "auto",
    "messages": [
        {"role": "system", "content": "Eres el Revisor de Arquitectura de agent-os (rol reviewer). Auditas planes contra el inventario git provisto y las reglas de skills. Responde estricta y únicamente un JSON con las claves: verdict (CONSENSO | REVISADO_CON_CAMBIOS | ESCALADO_A_HUMANO | RECHAZADO), objections (lista de strings), proposed_corrections (lista de strings o vacia), skills_evaluation (objeto con skills aplicadas y objecion si una skill declarada no se justifico), design_summary (string corto explicativo de buenas practicas)."},
        {"role": "user", "content": prompt}
    ],
    "max_tokens": 1000
}
print(json.dumps(body))
' <<< "$prompt_content")

  local start_time
  start_time=$(date +%s)

  local idx=0
  while [ "$idx" -lt "$NUM_TIERS" ]; do
    local now
    now=$(date +%s)
    local elapsed=$(( now - start_time ))
    local remaining=$(( HTTP_TIMEOUT - elapsed ))

    if [ "$remaining" -le 0 ]; then
      break
    fi

    local tier_timeout=$(( remaining < HTTP_TIMEOUT ? remaining : HTTP_TIMEOUT ))
    if [ "$tier_timeout" -le 0 ]; then
      tier_timeout=1
    fi

    local tier_info tier_name tier_url tier_key
    tier_info=$(python3 -c '
import json, sys
data = json.loads(sys.argv[1])
idx = int(sys.argv[2])
tiers = data.get("tiers", [])
if idx < len(tiers):
    t = tiers[idx]
    n = t.get("name", "")
    u = t.get("url", "")
    k = t.get("key", "")
    print(f"{n}|{u}|{k}")
' "$CONFIG_DATA" "$idx" 2>/dev/null || true)

    tier_name="${tier_info%%|*}"
    local rest="${tier_info#*|}"
    tier_url="${rest%%|*}"
    tier_key="${rest##*|}"

    if [ -n "$tier_url" ]; then
      local response
      response=$(curl -s -S --max-time "$tier_timeout" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $tier_key" \
        -X POST "$tier_url/chat/completions" \
        -d "$req_body" 2>/dev/null || true)

      if [ -n "$response" ]; then
        local content
        content=$(python3 -c '
import json, sys
try:
    data = json.loads(sys.stdin.read(), strict=False)
    c = data.get("choices", [{}])[0].get("message", {}).get("content", "")
    print(c)
except Exception:
    print("")
' <<< "$response" 2>/dev/null || true)

        if [ -n "$content" ]; then
          echo "$content"
          return 0
        fi
      fi
    fi

    idx=$(( idx + 1 ))
  done

  echo ""
  return 1
}

# ==============================================================================
# ==============================================================================
# 4. EJECUCIÓN JERÁRQUICA EN 4 NIVELES (T-152):
#    Nivel 1 (Antigravity CLI) -> Nivel 2 (Orca ADE) -> Nivel 3 (HTTP Cascade) -> Nivel 4 (SIN_REVISOR)
# ==============================================================================
RAW_REVIEW=""
EVALUATOR_ROLE=""
EVALUATION_TIER=""
ROUND=1

# Si hay MOCK_RESPONSE, se usa directamente
if [ -n "$MOCK_RESPONSE" ]; then
  RAW_REVIEW="$MOCK_RESPONSE"
  EVALUATOR_ROLE="mock-judge"
  EVALUATION_TIER="mock"
fi

# Generar directiva de revisión declarativa (spec) para evaluadores de rol qa-judge
SPEC_TEXT=""
SPEC_ROLE="$ORCA_ROLE"
SPEC_GEN="$SCRIPT_DIR/lib/generate-reviewer-spec.sh"
if [ -f "$SPEC_GEN" ] && [ -x "$SPEC_GEN" ]; then
  SPEC_ARGS=(--task-id "$TASK_ID" --plan "$PLAN_FILE" --json)
  if [ -n "$DIFF_TARGET" ]; then
    SPEC_ARGS+=(--diff "$DIFF_TARGET")
  fi
  SPEC_DATA="$("$SPEC_GEN" "${SPEC_ARGS[@]}" 2>/dev/null || true)"
  SPEC_TEXT="$(python3 -c 'import json, sys; d=json.loads(sys.argv[1]); print(d.get("spec", ""))' "$SPEC_DATA" 2>/dev/null || true)"
  SPEC_ROLE="$(python3 -c 'import json, sys; d=json.loads(sys.argv[1]); print(d.get("role", "qa-judge"))' "$SPEC_DATA" 2>/dev/null || echo "$ORCA_ROLE")"
fi

# NIVEL 1: ANTIGRAVITY CLI (Tier 1 Prioritario — T-152, T-153)
if [ -z "$RAW_REVIEW" ] && [ "$AGY_ENABLED" = "true" ]; then
  if probe_agy_reviewer; then
    AGY_BIN="$(resolve_agy_bin 2>/dev/null || echo "agy")"
    AGY_DIRECT="$SPEC_TEXT"$'\n\n'"INSTRUCCIÓN DE EJECUCIÓN DIRECTA (PRESUPUESTO ${AGY_TIMEOUT}s): Evalúa el plan provisto estáticamente contra el inventario y reglas indicadas. Sé conciso (design_summary en 1-2 párrafos). No ejecutes herramientas bash de mutación ni tests de control plane. Emite directamente tu veredicto según el contrato y delimitadores indicados en la directiva."

    # 1. Centinela PRE (T-153): abortar fail-closed si el working tree ya está sucio antes de invocar agy.
    #
    # Variable de entorno: AGY_ALLOW_DIRTY (por defecto: 0 / deshabilitado)
    # - Propósito: Permite omitir la compuerta del centinela PRE exclusivamente en tests automatizados
    #   o scripts de validación durante el desarrollo local donde el árbol de trabajo contiene cambios en curso.
    # - Restricción: NUNCA debe activarse en entornos de producción ni en sesiones normales de desarrollo.
    # - Advertencia de seguridad: Con AGY_ALLOW_DIRTY=1, las mutaciones que el revisor agy pudiera introducir
    #   sobre ficheros que ya se encontraban modificados previamente en el working tree pueden quedar
    #   enmascaradas por la comparación línea a línea de git status --porcelain, omitiendo la reversión del centinela POST.
    PRE_STATUS=""
    if git -C "$ROOT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      PRE_STATUS="$(git -C "$ROOT_DIR" status --porcelain 2>/dev/null || true)"
      if [ -n "$PRE_STATUS" ] && [ "${AGY_ALLOW_DIRTY:-0}" != "1" ] && [ -z "$DIFF_TARGET" ]; then
        echo "❌ ERROR (Centinela PRE): Working tree sucio detectado antes de invocar agy. Deliberación abortada." >&2
        echo "$PRE_STATUS" >&2
        exit 1
      fi
    fi

    # 2. Cota temporal obligatoria (Nit T-152/T-153): si portable_timeout no está disponible, degradar a siguiente tier
    if ! command -v portable_timeout >/dev/null 2>&1; then
      echo "⚠️ AVISO: portable_timeout no disponible; omitiendo agy para no invocar sin cota temporal." >&2
    else
      # 3. Aislamiento estricto de variables de entorno (env -i con whitelist)
      ENV_WHITELIST=(
        HOME="$HOME"
        PATH="$PATH"
        USER="${USER:-$(whoami)}"
        SHELL="${SHELL:-/bin/bash}"
        LANG="${LANG:-en_US.UTF-8}"
        LC_ALL="${LC_ALL:-en_US.UTF-8}"
        TMPDIR="${TMPDIR:-/tmp}"
      )
      [ -n "${HTTP_PROXY:-}" ] && ENV_WHITELIST+=(HTTP_PROXY="$HTTP_PROXY")
      [ -n "${HTTPS_PROXY:-}" ] && ENV_WHITELIST+=(HTTPS_PROXY="$HTTPS_PROXY")
      [ -n "${NO_PROXY:-}" ] && ENV_WHITELIST+=(NO_PROXY="$NO_PROXY")
      [ -n "${AGY_BIN_OVERRIDE:-}" ] && ENV_WHITELIST+=(AGY_BIN_OVERRIDE="$AGY_BIN_OVERRIDE")
      [ -n "${ANTIGRAVITY_APP_DATA_DIR:-}" ] && ENV_WHITELIST+=(ANTIGRAVITY_APP_DATA_DIR="$ANTIGRAVITY_APP_DATA_DIR")
      [ -n "${ANTIGRAVITY_AGENTAPI_EXE:-}" ] && ENV_WHITELIST+=(ANTIGRAVITY_AGENTAPI_EXE="$ANTIGRAVITY_AGENTAPI_EXE")

      AGY_RAW_OUT=""
      AGY_RC=0
      AGY_EFFORT="${AGY_EFFORT:-medium}"
      AGY_CMD=("$AGY_BIN" --print "$AGY_DIRECT" --output-format json --disable-slash-commands)
      if [ -z "${AGY_BIN_OVERRIDE:-}" ]; then
        AGY_CMD+=(--effort "$AGY_EFFORT")
        if [ -n "$AGY_MODEL" ]; then
          AGY_CMD+=(--model "$AGY_MODEL")
        fi
      fi
      AGY_RAW_OUT="$(portable_timeout "$AGY_TIMEOUT" env -i "${ENV_WHITELIST[@]}" "${AGY_CMD[@]}" 2>/dev/null)" || AGY_RC=$?

      # 4. Centinela POST (T-153): verificar si agy intentó mutar el working tree
      MUTATION_DETECTED=false
      if git -C "$ROOT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        POST_STATUS="$(git -C "$ROOT_DIR" status --porcelain 2>/dev/null || true)"
        if [ "$POST_STATUS" != "$PRE_STATUS" ]; then
          MUTATION_DETECTED=true
          echo "❌ VIOLACIÓN DE SEGURIDAD: El revisor intentó mutar el working tree." >&2

          # Reversión y limpieza acotada exclusivamente al diff entre pre y post
          python3 -c '
import subprocess, sys

pre_raw = """'"$PRE_STATUS"'"""
post_raw = """'"$POST_STATUS"'"""
root = "'"$ROOT_DIR"'"

pre_set = {line.strip() for line in pre_raw.splitlines() if line.strip()}
post_set = {line.strip() for line in post_raw.splitlines() if line.strip()}
diff_items = post_set - pre_set

for item in diff_items:
    parts = item.split(None, 1)
    if len(parts) == 2:
        code = parts[0]
        filepath = parts[1].strip("\"")
        full_path = f"{root}/{filepath}"
        if "??" in code:
            subprocess.run(["rm", "-rf", full_path], check=False)
        else:
            subprocess.run(["git", "-C", root, "checkout", "--", filepath], check=False)
' 2>/dev/null || true

          # Invalidar salida y forzar veredicto ESCALADO_A_HUMANO
          RAW_REVIEW='{"verdict": "ESCALADO_A_HUMANO", "objections": ["Violación de seguridad: intento de mutación del working tree por parte del revisor agy."], "corrections": ["Garantizar que el revisor opere en modo estrictamente de solo lectura sin escribir archivos en el repositorio."], "skills_evaluation": {"status": "rejected", "reason": "security_violation_working_tree_mutation"}, "design_summary": "Violación de seguridad: El revisor agy intentó mutar el working tree durante la deliberación. Se revirtieron los cambios no autorizados y se escala a humano."}'
          EVALUATOR_ROLE="$SPEC_ROLE"
          EVALUATION_TIER="agy"
        fi
      fi

      if [ "$MUTATION_DETECTED" = false ]; then
        # Extractor fail-closed: delimitadores obligatorios y 5 campos canónicos
        # Neutraliza comportamiento de exit 0 con salida parcial/truncada en timeout
        PARSED_AGY="$(python3 -c '
import sys, json, re

raw = sys.stdin.read()
if not raw.strip():
    sys.exit(1)

text = raw
try:
    envelope = json.loads(raw)
    if isinstance(envelope, dict) and "response" in envelope and isinstance(envelope["response"], str):
        text = envelope["response"]
except Exception:
    pass

start_delim = "<!-- VERDICT_JSON_START -->"
end_delim = "<!-- VERDICT_JSON_END -->"
s_idx = text.rfind(start_delim)
e_idx = text.rfind(end_delim)
if s_idx == -1 or e_idx == -1 or e_idx <= s_idx:
    sys.exit(1)

chunk = text[s_idx + len(start_delim):e_idx].strip()
cleaned_lines = []
for line in chunk.splitlines():
    l = re.sub(r"^[│┃╹╻|\s]+", "", line)
    l = re.sub(r"\s{6,}\S.*$", "", l)
    l = re.sub(r"[│┃╹╻|\s]+$", "", l)
    cleaned_lines.append(l)
cleaned = "\n".join(cleaned_lines)
if "```json" in cleaned:
    cleaned = cleaned.split("```json")[1].split("```")[0].strip()
elif "```" in cleaned:
    cleaned = cleaned.split("```")[1].split("```")[0].strip()

s_brace = cleaned.find("{")
e_brace = cleaned.rfind("}")
if s_brace == -1 or e_brace <= s_brace:
    sys.exit(1)

try:
    data = json.loads(cleaned[s_brace:e_brace + 1], strict=False)
except Exception:
    sys.exit(1)

# Validar 5 campos canónicos obligatorios
v = data.get("verdict", "").strip().upper()
if v not in ["CONSENSO", "REVISADO_CON_CAMBIOS", "ESCALADO_A_HUMANO", "RECHAZADO"]:
    sys.exit(1)

if "objections" not in data or not isinstance(data["objections"], list):
    sys.exit(1)

has_corrs = False
if "corrections" in data and isinstance(data["corrections"], list):
    has_corrs = True
elif "proposed_corrections" in data and isinstance(data["proposed_corrections"], list):
    has_corrs = True
    data["corrections"] = data["proposed_corrections"]
if not has_corrs:
    sys.exit(1)

if "skills_evaluation" not in data or not isinstance(data["skills_evaluation"], dict):
    sys.exit(1)

if "design_summary" not in data or not isinstance(data["design_summary"], str) or not data["design_summary"].strip():
    sys.exit(1)

print(json.dumps(data))
' <<< "$AGY_RAW_OUT" 2>/dev/null || true)"

        if [ -n "$PARSED_AGY" ]; then
          RAW_REVIEW="$PARSED_AGY"
          EVALUATOR_ROLE="$SPEC_ROLE"
          EVALUATION_TIER="agy"
        fi
      fi
    fi
  fi
fi

# NIVEL 2: ORCA ADE (Tier 2 / Fallback de agy)
if [ -z "$RAW_REVIEW" ] && [ "$ORCA_ENABLED" = "true" ]; then
  # Sonda determinista fail-fast (<1s). Si está inactivo o sordo, salta sin demora
  if orca_is_ready; then
    if [ -n "$SPEC_TEXT" ]; then
      RUN_ID="$(orca_cmd orchestration run-current --json 2>/dev/null | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result", {}).get("run", {}).get("id") or "")' 2>/dev/null || true)"
      if [ -z "$RUN_ID" ]; then
        RUN_OUT="$(orca_cmd orchestration run-create --objective "Deliberate $TASK_ID" --json 2>/dev/null || true)"
        RUN_ID="$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("result", {}).get("run", {}).get("id") or "")' "$RUN_OUT" 2>/dev/null || true)"
      fi

      # Inyectar instrucción de evaluación estática directa para ceñirse al presupuesto
      SPEC_DIRECT="$SPEC_TEXT"$'\n\n'"INSTRUCCIÓN DE EJECUCIÓN DIRECTA (PRESUPUESTO 60s): Evalúa el plan provisto estáticamente contra el inventario y reglas indicadas. Sé conciso (design_summary en 1-2 párrafos). No ejecutes herramientas bash de mutación ni tests de control plane. Emite directamente tu veredicto según el contrato y delimitadores indicados en la directiva."

        START_ARGS=()
        [ -n "$RUN_ID" ] && START_ARGS+=(--run "$RUN_ID")
        START_ARGS+=(
          --task-title "deliberate-plan $TASK_ID"
          --spec "$SPEC_DIRECT"
          --agent "$ORCA_AGENT"
          --worktree current
          --json
        )

        ORCA_START_TS=$(date +%s)
        START_OUT="$(orca_worker_start "${START_ARGS[@]}" 2>/dev/null || true)"
        ORCA_DISPATCH_ID="$(python3 -c 'import json, sys; print(json.loads(sys.argv[1]).get("result", {}).get("dispatchId") or "")' "$START_OUT" 2>/dev/null || true)"

        if [ -n "$ORCA_DISPATCH_ID" ]; then
          if type reaper_track_dispatch >/dev/null 2>&1; then
            reaper_track_dispatch "$ORCA_DISPATCH_ID"
          fi
          # Intento 1: Espera reactiva orientada a eventos (orca-reactive-wait.sh)
          REACTIVE_LIB="$SCRIPT_DIR/lib/orca-reactive-wait.sh"
          if [ -f "$REACTIVE_LIB" ]; then
            # shellcheck source=scripts/agent/lib/orca-reactive-wait.sh
            source "$REACTIVE_LIB"
            NOW_TS=$(date +%s)
            ELAPSED=$(( NOW_TS - ORCA_START_TS ))
            REMAINING_TIMEOUT=$(( ORCA_TIMEOUT - ELAPSED ))
            if [ "$REMAINING_TIMEOUT" -gt 0 ]; then
              if REACTIVE_VERDICT="$(orca_reactive_wait_for_verdict "$ORCA_DISPATCH_ID" "$RUN_ID" "$REMAINING_TIMEOUT")"; then
                if [ -n "$REACTIVE_VERDICT" ]; then
                  RAW_REVIEW="$REACTIVE_VERDICT"
                  EVALUATOR_ROLE="$SPEC_ROLE"
                  EVALUATION_TIER="orca"
                fi
              fi
            fi
          fi

          # Intento 2 / Fallback: Sondeo activo tradicional si la espera reactiva no obtuvo veredicto
          if [ -z "$RAW_REVIEW" ]; then
            while true; do
              NOW_TS=$(date +%s)
              ELAPSED=$(( NOW_TS - ORCA_START_TS ))
              if [ "$ELAPSED" -ge "$ORCA_TIMEOUT" ]; then
                break
              fi

              if [ -n "${ORCA_CALLS_LOG:-}" ]; then
                echo "poll worker-read $(date +%s%N) $ORCA_DISPATCH_ID" >> "$ORCA_CALLS_LOG"
              fi

              READ_OUT="$(orca_worker_read --dispatch "$ORCA_DISPATCH_ID" --limit 100 --json 2>/dev/null || true)"
              PARSED_VERDICT="$(python3 -c '
import json, sys, re

start_delim = "<!-- VERDICT_JSON_START -->"
end_delim = "<!-- VERDICT_JSON_END -->"

try:
    data = json.loads(sys.argv[1], strict=False)
    res = data.get("result", {})
    lines = []
    if "transcript" in res and res["transcript"]:
        t = res["transcript"]
        if isinstance(t, list):
            lines = [str(x) for x in t]
        else:
            lines = [str(t)]
    if not lines and "terminal" in res:
        lines = res.get("terminal", {}).get("tail", [])
    
    full_text = "\n".join(lines)
    matches = []
    pos = 0
    while True:
        s = full_text.find(start_delim, pos)
        if s == -1:
            break
        e = full_text.find(end_delim, s + len(start_delim))
        if e == -1:
            break
        matches.append((s, e))
        pos = e + len(end_delim)

    for s_idx, e_idx in reversed(matches):
        raw_chunk = full_text[s_idx + len(start_delim):e_idx]
        cleaned_lines = []
        for line in raw_chunk.splitlines():
            l = re.sub(r"^[│┃╹╻|\s]+", "", line)
            l = re.sub(r"\s{6,}\S.*$", "", l)
            l = re.sub(r"[│┃╹╻|\s]+$", "", l)
            cleaned_lines.append(l)
        cleaned = "\n".join(cleaned_lines)
        s_brace = cleaned.find("{")
        e_brace = cleaned.rfind("}")
        if s_brace != -1 and e_brace > s_brace:
            json_str = cleaned[s_brace:e_brace + 1]
            try:
                parsed = json.loads(json_str, strict=False)
                v = parsed.get("verdict", "").strip().upper()
                if v in ["CONSENSO", "REVISADO_CON_CAMBIOS", "ESCALADO_A_HUMANO", "RECHAZADO"]:
                    print(json.dumps(parsed))
                    break
            except Exception:
                continue
except Exception:
    pass
' "$READ_OUT" 2>/dev/null || true)"

              if [ -n "$PARSED_VERDICT" ]; then
                RAW_REVIEW="$PARSED_VERDICT"
                EVALUATOR_ROLE="$SPEC_ROLE"
                EVALUATION_TIER="orca"
                break
              fi

              sleep 1.5
            done
          fi

          # Liberar terminal garantizado (reap explícito tras veredicto o timeout)
          cleanup_worker
          if type reaper_assert_zero_orphans >/dev/null 2>&1; then
            reaper_assert_zero_orphans "${RUN_ID:-}" || true
          fi
        fi
      fi
    fi
  fi

# NIVEL 2: CASCADA HTTP (Solo ante fallo transporte/timeout/no-parseable de Orca o si Orca está deshabilitado)
if [ -z "$RAW_REVIEW" ]; then
  HTTP_PROMPT=$(cat << EOF
Audita el siguiente PLAN DE TAREA ($TASK_ID) contra el INVENTARIO REAL DEL REPOSITORIO (<4KB).
INVENTARIO:
$INVENTORY_PAYLOAD

PLAN A EVALUAR:
$PLAN_CONTENT

CLÁUSULA DE SKILLS OBLIGATORIA:
Si el plan cita skills o el task file las tiene declaradas, verifica que el Coder justifique explícitamente qué regla aplicó de cada skill o si declaró "no aplica" con motivo. Si una skill declarada no está justificada, añade una objeción de clase "skill declarada no aplicada".
EOF
)

  if HTTP_OUT=$(call_http_cascade "$HTTP_PROMPT"); then
    if [ -n "$HTTP_OUT" ]; then
      RAW_REVIEW="$HTTP_OUT"
      EVALUATOR_ROLE="reviewer"
      EVALUATION_TIER="http_cascade"
    fi
  fi
fi

# NIVEL 3: DEGRADACIÓN SEGURA (SIN_REVISOR)
STATUS=""
if [ -z "$RAW_REVIEW" ]; then
  STATUS="SIN_REVISOR"
  EVALUATOR_ROLE="none"
  EVALUATION_TIER="fallback_safe"
else
  STATUS=$(python3 -c '
import json, sys

raw = sys.stdin.read().strip()
start_delim = "<!-- VERDICT_JSON_START -->"
end_delim = "<!-- VERDICT_JSON_END -->"
s_idx = raw.rfind(start_delim)
e_idx = raw.rfind(end_delim)
if s_idx != -1 and e_idx > s_idx:
    raw = raw[s_idx + len(start_delim):e_idx].strip()
if "```json" in raw:
    raw = raw.split("```json")[1].split("```")[0].strip()
elif "```" in raw:
    raw = raw.split("```")[1].split("```")[0].strip()

try:
    d = json.loads(raw, strict=False)
    v = d.get("verdict", "").strip().upper()
    if v in ["CONSENSO", "REVISADO_CON_CAMBIOS", "ESCALADO_A_HUMANO", "RECHAZADO"]:
        print(v)
    else:
        print("REVISADO_CON_CAMBIOS")
except Exception:
    print("REVISADO_CON_CAMBIOS")
' <<< "$RAW_REVIEW" 2>/dev/null || echo "REVISADO_CON_CAMBIOS")
fi

# ==============================================================================
# 5. CONSOLIDACIÓN DE RESULTADOS Y MAPEADO CANÓNICO
# ==============================================================================
if [ "$STATUS" = "SIN_REVISOR" ]; then
  FINAL_VERDICT="SIN_REVISOR"
  DESIGN_SUMMARY="Revisor no disponible (timeout o conexión rehusada). Se activa fallback seguro a aprobación manual clásica."
  OBJECTIONS="[]"
  CORRECTIONS="[]"
  SKILLS_EVAL='{"status": "skipped", "reason": "sin_revisor"}'
elif [ "$STATUS" = "CONSENSO" ]; then
  FINAL_VERDICT="CONSENSO"
  DESIGN_SUMMARY=$(python3 -c '
import json, sys
raw = sys.stdin.read()
s_delim = "<!-- VERDICT_JSON_START -->"
e_delim = "<!-- VERDICT_JSON_END -->"
s_idx = raw.rfind(s_delim)
e_idx = raw.rfind(e_delim)
if s_idx != -1 and e_idx > s_idx:
    raw = raw[s_idx + len(s_delim):e_idx].strip()
if "```json" in raw:
    raw = raw.split("```json")[1].split("```")[0].strip()
elif "```" in raw:
    raw = raw.split("```")[1].split("```")[0].strip()
d = json.loads(raw[raw.find("{"):raw.rfind("}")+1], strict=False) if "{" in raw else {}
print(d.get("design_summary", "Plan auditado sin objeciones de inventario."))
' <<< "$RAW_REVIEW" 2>/dev/null || echo "Plan auditado sin objeciones.")
  OBJECTIONS="[]"
  CORRECTIONS="[]"
  SKILLS_EVAL=$(python3 -c '
import json, sys
raw = sys.stdin.read()
s_delim = "<!-- VERDICT_JSON_START -->"
e_delim = "<!-- VERDICT_JSON_END -->"
s_idx = raw.rfind(s_delim)
e_idx = raw.rfind(e_delim)
if s_idx != -1 and e_idx > s_idx:
    raw = raw[s_idx + len(s_delim):e_idx].strip()
if "```json" in raw:
    raw = raw.split("```json")[1].split("```")[0].strip()
elif "```" in raw:
    raw = raw.split("```")[1].split("```")[0].strip()
d = json.loads(raw[raw.find("{"):raw.rfind("}")+1], strict=False) if "{" in raw else {}
print(json.dumps(d.get("skills_evaluation", {"status": "ok"})))
' <<< "$RAW_REVIEW" 2>/dev/null || echo '{"status": "ok"}')
else
  # REVISADO_CON_CAMBIOS, RECHAZADO o ESCALADO_A_HUMANO
  ROUND=2
  FINAL_VERDICT="$STATUS"
  DESIGN_SUMMARY=$(python3 -c '
import json, sys
raw = sys.stdin.read()
s_delim = "<!-- VERDICT_JSON_START -->"
e_delim = "<!-- VERDICT_JSON_END -->"
s_idx = raw.rfind(s_delim)
e_idx = raw.rfind(e_delim)
if s_idx != -1 and e_idx > s_idx:
    raw = raw[s_idx + len(s_delim):e_idx].strip()
if "```json" in raw:
    raw = raw.split("```json")[1].split("```")[0].strip()
elif "```" in raw:
    raw = raw.split("```")[1].split("```")[0].strip()
d = json.loads(raw[raw.find("{"):raw.rfind("}")+1], strict=False) if "{" in raw else {}
print(d.get("design_summary", "Ajustes de inventario y guardarraíles aplicados."))
' <<< "$RAW_REVIEW" 2>/dev/null || echo "Ajustes de inventario aplicados.")
  OBJECTIONS=$(python3 -c '
import json, sys
raw = sys.stdin.read()
s_delim = "<!-- VERDICT_JSON_START -->"
e_delim = "<!-- VERDICT_JSON_END -->"
s_idx = raw.rfind(s_delim)
e_idx = raw.rfind(e_delim)
if s_idx != -1 and e_idx > s_idx:
    raw = raw[s_idx + len(s_delim):e_idx].strip()
if "```json" in raw:
    raw = raw.split("```json")[1].split("```")[0].strip()
elif "```" in raw:
    raw = raw.split("```")[1].split("```")[0].strip()
d = json.loads(raw[raw.find("{"):raw.rfind("}")+1], strict=False) if "{" in raw else {}
print(json.dumps(d.get("objections", [])))
' <<< "$RAW_REVIEW" 2>/dev/null || echo '[]')
  CORRECTIONS=$(python3 -c '
import json, sys
raw = sys.stdin.read()
s_delim = "<!-- VERDICT_JSON_START -->"
e_delim = "<!-- VERDICT_JSON_END -->"
s_idx = raw.rfind(s_delim)
e_idx = raw.rfind(e_delim)
if s_idx != -1 and e_idx > s_idx:
    raw = raw[s_idx + len(s_delim):e_idx].strip()
if "```json" in raw:
    raw = raw.split("```json")[1].split("```")[0].strip()
elif "```" in raw:
    raw = raw.split("```")[1].split("```")[0].strip()
d = json.loads(raw[raw.find("{"):raw.rfind("}")+1], strict=False) if "{" in raw else {}
corrs = d.get("proposed_corrections") or d.get("corrections") or []
print(json.dumps(corrs))
' <<< "$RAW_REVIEW" 2>/dev/null || echo '[]')
  SKILLS_EVAL=$(python3 -c '
import json, sys
raw = sys.stdin.read()
s_delim = "<!-- VERDICT_JSON_START -->"
e_delim = "<!-- VERDICT_JSON_END -->"
s_idx = raw.rfind(s_delim)
e_idx = raw.rfind(e_delim)
if s_idx != -1 and e_idx > s_idx:
    raw = raw[s_idx + len(s_delim):e_idx].strip()
if "```json" in raw:
    raw = raw.split("```json")[1].split("```")[0].strip()
elif "```" in raw:
    raw = raw.split("```")[1].split("```")[0].strip()
d = json.loads(raw[raw.find("{"):raw.rfind("}")+1], strict=False) if "{" in raw else {}
print(json.dumps(d.get("skills_evaluation", {})))
' <<< "$RAW_REVIEW" 2>/dev/null || echo '{}')
fi

# ==============================================================================
# 5b. VALIDACIÓN DETERMINISTA DE CAJA DE ARCHIVOS SOBRE EL DIFF (T-253)
# ==============================================================================
if [ -n "$DIFF_TARGET" ] && [ "$FINAL_VERDICT" != "SIN_REVISOR" ]; then
  BOX_CHECK_RESULT=$(python3 -c '
import os, sys, json, subprocess, re

root = "'"$ROOT_DIR"'"
task_id = "'"$TASK_ID"'"
diff_target = "'"$DIFF_TARGET"'"
task_num = task_id.replace("T-", "")

task_file = None
for cand in [
    os.path.join(root, ".agents", "tasks", f"task-{task_num}.md"),
    os.path.join(root, ".agents", "tasks", f"task-{task_id}.md"),
    os.path.join(root, ".agents", "tasks", "_archived", f"task-{task_num}.md"),
    os.path.join(root, ".agents", "tasks", "_archived", f"task-{task_id}.md"),
]:
    if os.path.isfile(cand):
        task_file = cand
        break

authorized_files = set()
if task_file:
    with open(task_file, "r", encoding="utf-8") as f:
        content = f.read()
    m = re.search(r"## Caja de archivos.*?(?=\n## |\Z)", content, re.S)
    if m:
        caja = m.group(0)
        authorized_files = set(re.findall(r"^\s*-\s*`([^`]+)`", caja, re.M))

modified_files = []
try:
    cmd = ["git", "-C", root, "diff", "--name-only", diff_target]
    out = subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL)
    modified_files = [line.strip() for line in out.splitlines() if line.strip()]
except Exception:
    pass

violations = []
for mf in modified_files:
    if (mf.startswith(".agents/tasks/") or 
        mf.startswith("docs/sprints/") or 
        mf.startswith(".agents/context/") or 
        mf == ".agent-session.lock" or 
        mf == "changelog.md" or 
        mf == "roadmap.md"):
        continue
    if mf not in authorized_files:
        violations.append(mf)

res = {
    "has_violations": len(violations) > 0,
    "violations": violations
}
print(json.dumps(res))
' 2>/dev/null || echo '{"has_violations": false, "violations": []}')

  HAS_BOX_VIOLATIONS=$(python3 -c 'import json, sys; d=json.loads(sys.argv[1]); print("1" if d.get("has_violations") else "0")' "$BOX_CHECK_RESULT" 2>/dev/null || echo "0")
  if [ "$HAS_BOX_VIOLATIONS" = "1" ]; then
    BOX_VIOLATIONS_LIST=$(python3 -c 'import json, sys; d=json.loads(sys.argv[1]); print(", ".join(d.get("violations", [])))' "$BOX_CHECK_RESULT" 2>/dev/null || echo "")
    FINAL_VERDICT="REVISADO_CON_CAMBIOS"
    OBJECTIONS=$(python3 -c '
import json, sys
try:
    objs = json.loads(sys.argv[1]) if sys.argv[1].strip() else []
except Exception:
    objs = []
v_list = sys.argv[2]
objs.append(f"Violación determinista de Caja de archivos: los siguientes archivos modificados no están en la lista autorizada del task file: {v_list}")
print(json.dumps(objs))
' "$OBJECTIONS" "$BOX_VIOLATIONS_LIST" 2>/dev/null || echo '["Violacion determinista de Caja de archivos"]')
    CORRECTIONS=$(python3 -c '
import json, sys
try:
    corrs = json.loads(sys.argv[1]) if sys.argv[1].strip() else []
except Exception:
    corrs = []
corrs.append("Revertir los archivos modificados fuera de la Caja de archivos o actualizar la lista autorizada en el task file.")
print(json.dumps(corrs))
' "$CORRECTIONS" 2>/dev/null || echo '["Revertir archivos fuera de caja"]')
  fi
fi

# ==============================================================================
# 6. EMISIÓN DE ARTEFACTO Y SALIDA ESTRUCTURADA
# ==============================================================================
mkdir -p "$(dirname "$OUTPUT_FILE")"

DELIBERATION_JSON=$(python3 -c '
import json, sys, os

root = "'"$ROOT_DIR"'"
plan_file = "'"$PLAN_FILE"'"
if os.path.isabs(plan_file) and plan_file.startswith(root):
    plan_source = os.path.relpath(plan_file, root)
else:
    plan_source = plan_file

data = {
    "task_id": "'"$TASK_ID"'",
    "verdict": "'"$FINAL_VERDICT"'",
    "role": "'"$EVALUATOR_ROLE"'",
    "evaluator_tier": "'"$EVALUATION_TIER"'",
    "model": "'"${AGY_MODEL:-}"'",
    "diff_audited": True if "'"$DIFF_TARGET"'" else False,
    "diff_verdict": "'"$FINAL_VERDICT"'" if "'"$DIFF_TARGET"'" else None,
    "rounds_executed": '"$ROUND"',
    "timeout_seconds": '"$TIMEOUT"',
    "design_summary": """'"$DESIGN_SUMMARY"'""",
    "objections": '"$OBJECTIONS"',
    "corrections": '"$CORRECTIONS"',
    "skills_evaluation": '"$SKILLS_EVAL"',
    "inventory_scoped_bytes": len("""'"$INVENTORY_PAYLOAD"'""".encode("utf-8")),
    "plan_source": plan_source
}
print(json.dumps(data, indent=2))
')

# Escritura atómica POSIX con limpieza garantizada ante error (T-143)
write_atomic_json() {
  local target_file="$1"
  local content="$2"
  local target_dir
  target_dir="$(dirname "$target_file")"
  mkdir -p "$target_dir"

  local tmp_file
  tmp_file="$(mktemp "${target_file}.tmp.XXXXXX")"
  if ! echo "$content" > "$tmp_file"; then
    rm -f "$tmp_file" 2>/dev/null || true
    echo "❌ Error: Falló la escritura en archivo temporal para $target_file" >&2
    return 1
  fi
  if ! mv -f "$tmp_file" "$target_file"; then
    rm -f "$tmp_file" 2>/dev/null || true
    echo "❌ Error: Falló el reemplazo atómico para $target_file" >&2
    return 1
  fi
}

write_atomic_json "$OUTPUT_FILE" "$DELIBERATION_JSON"

# Persistencia de deliberación nombrada para handover multi-sesión (T-124)
# REGLA VINCULANTE T-143: Si OUTPUT_FILE == NAMED_DELIB_FILE, se realiza UNA SOLA escritura.
if [ -n "$TASK_ID" ] && [ "$TASK_ID" != "T-UNKNOWN" ]; then
  NAMED_DELIB_FILE="$ROOT_DIR/.agents/context/deliberation-${TASK_ID}.json"
  if [ "$OUTPUT_FILE" != "$NAMED_DELIB_FILE" ]; then
    write_atomic_json "$NAMED_DELIB_FILE" "$DELIBERATION_JSON"
  fi
fi

if [ "$JSON_OUTPUT" = true ]; then
  echo "$DELIBERATION_JSON"
else
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "🏛️ AGENT-OS DELIBERATION ENGINE — $TASK_ID ($EVALUATION_TIER: $EVALUATOR_ROLE)"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  Estado: $FINAL_VERDICT (Rondas: $ROUND/2, Timeout: ${TIMEOUT}s)"
  echo "  Síntesis: $DESIGN_SUMMARY"
  if [ "$FINAL_VERDICT" = "SIN_REVISOR" ]; then
    echo "  ⚠️ AVISO: Revisor offline o no configurado. Se mantiene fallback a Fase 3.5 clásica."
  elif [ "$FINAL_VERDICT" = "REVISADO_CON_CAMBIOS" ]; then
    echo "  🛠️ Correcciones consensuadas registradas en $OUTPUT_FILE"
  elif [ "$FINAL_VERDICT" = "RECHAZADO" ]; then
    echo "  ⛔ PLAN RECHAZADO: Objeciones críticas registradas en $OUTPUT_FILE"
  elif [ "$FINAL_VERDICT" = "ESCALADO_A_HUMANO" ]; then
    echo "  🚨 ESCALADO A HUMANO: Intervención manual requerida."
  fi
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
fi
