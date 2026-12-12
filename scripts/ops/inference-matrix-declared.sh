#!/usr/bin/env bash
# inference-matrix-declared.sh — T-273: capa "declared" de inference-matrix.
#
# Lee los modelos DECLARADOS en ~/.config/opencode/opencode.jsonc (solo
# nombres de proveedor e IDs de modelo; nunca claves) y, con --probe/--report,
# los valida con probes mínimos secuenciales: texto ("pong") + tools x3
# eco(valor=42). Clasifica: ok | cooldown | 429 | error | no-tool-call.
#
# Alcance T-273: solo lectura / stubs. El defecto es --stub (sin red).
# --no-stub es explícito y directo contra la baseURL declarada.
# Sin --apply: nunca modifica la configuración. Patrón de inference-e2e.sh
# (eco 42, classify) y contrato JSON de los adaptadores T-269.
#
# Exit: 0 ok | 20 precondición | 30 error | 64 uso
set -euo pipefail

MODE="--check"
export DECLARED_STUB=1
export DECLARED_CONFIG="${OPENCODE_CONFIG:-$HOME/.config/opencode/opencode.jsonc}"
export DECLARED_PAUSE="1"
export DECLARED_LIMIT=""
export DECLARED_TIMEOUT="45"
export DECLARED_MD_OUT=""
declare -a _PROVS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check|--declared|--probe|--report) MODE="$1"; shift ;;
    --json) MODE="--check"; shift ;;
    --stub) DECLARED_STUB=1; shift ;;
    --no-stub) DECLARED_STUB=0; shift ;;
    --config) DECLARED_CONFIG="${2:-}"; shift 2 ;;
    --pause) DECLARED_PAUSE="${2:-1}"; shift 2 ;;
    --limit) DECLARED_LIMIT="${2:-}"; shift 2 ;;
    --provider) _PROVS+=("${2:-}"); shift 2 ;;
    --timeout) DECLARED_TIMEOUT="${2:-45}"; shift 2 ;;
    --md-out) DECLARED_MD_OUT="${2:-}"; shift 2 ;;
    -h|--help)
      cat <<'EOF'
Uso: bash scripts/ops/inference-matrix-declared.sh [--check|--declared|--probe|--report]
       [--config PATH] [--pause SEG] [--stub|--no-stub] [--limit N]
       [--provider ID]... [--timeout SEG] [--md-out FILE]

  --check     Contrato T-269 (JSON solo lectura, defecto).
  --declared  Lista modelos declarados (sin probes ni red).
  --probe     declared + probe texto/tools x3 secuencial con pausa.
  --report    Igual que --probe + tabla Markdown (stderr o --md-out).
  --stub      Sin red, salidas literales de ejemplo (defecto en T-273).
  --no-stub   Probes reales contra la baseURL declarada (explícito).
Exit: 0 ok | 20 precondición | 30 error | 64 uso
EOF
      exit 0 ;;
    *) echo "Argumento desconocido: $1" >&2; exit 64 ;;
  esac
done

export DECLARED_MODE="$MODE"
export DECLARED_PROVIDERS="${_PROVS[*]:-}"

python3 - <<'PY'
import json, os, re, sys, time, urllib.error, urllib.request

MODE = os.environ.get("DECLARED_MODE", "--check")
STUB = os.environ.get("DECLARED_STUB", "1") == "1"
CONFIG = os.environ.get("DECLARED_CONFIG", "")
PAUSE = float(os.environ.get("DECLARED_PAUSE") or 1)
LIMIT = os.environ.get("DECLARED_LIMIT") or ""
TIMEOUT = int(float(os.environ.get("DECLARED_TIMEOUT") or 45))
MD_OUT = os.environ.get("DECLARED_MD_OUT") or ""
FILTERS = set((os.environ.get("DECLARED_PROVIDERS") or "").split())

def fail(code, msg, pre=None):
    print(json.dumps({"error": msg, "apply_allowed": False,
                      "preconditions": pre or [], "results": []},
                     indent=2, ensure_ascii=False))
    sys.exit(code)

def read_jsonc(path):
    text = open(path).read()
    lines, in_block = [], False
    for line in text.split("\n"):
        s = line
        if in_block:
            if "*/" in s:
                s = s[s.index("*/") + 2:]; in_block = False
            else:
                continue
        if "/*" in s:
            if "*/" in s:
                s = s[:s.index("/*")] + s[s.index("*/") + 2:]
            else:
                s = s[:s.index("/*")]; in_block = True
        if "//" in s and "http" not in s:
            s = s[:s.index("//")]
        lines.append(s)
    return json.loads(re.sub(r",(\s*[}\]])", r"\1", "\n".join(lines)))

preconditions = []
if not CONFIG or not os.path.isfile(CONFIG) or not os.access(CONFIG, os.R_OK):
    fail(20, "opencode.jsonc no existe o no es legible",
         ["opencode.jsonc existe y es legible: NO"])
preconditions.append("opencode.jsonc existe y es legible")

try:
    cfg = read_jsonc(CONFIG)
except Exception:
    fail(20, "opencode.jsonc no parseable como JSONC",
         preconditions + ["extracción JSONC válida: NO"])

providers = []  # {provider, credential_declared, base_url, api_key, models:[{id,name}]}
current = cfg.get("model") or cfg.get("small_model") or None
for section in ("provider", "providers"):
    for pid, pcfg in (cfg.get(section) or {}).items():
        if not isinstance(pcfg, dict):
            continue
        opts = pcfg.get("options") if isinstance(pcfg.get("options"), dict) else {}
        models = []
        raw = pcfg.get("models") or {}
        items = raw.items() if isinstance(raw, dict) else [(m, {}) for m in raw]
        for mid, entry in items:
            if isinstance(entry, dict) and entry.get("disabled") is True:
                continue
            name = entry.get("name") if isinstance(entry, dict) else None
            models.append({"id": str(mid), "name": str(name) if name else None})
        providers.append({
            "provider": str(pid), "section": section,
            "credential_declared": bool(opts.get("apiKey")),
            "base_url": opts.get("baseURL"), "api_key": opts.get("apiKey"),
            "models": models,
        })

declared = []
for p in providers:
    if FILTERS and p["provider"] not in FILTERS:
        continue
    for m in p["models"]:
        declared.append({**m, "provider": p["provider"],
                         "credential_declared": p["credential_declared"]})
if LIMIT:
    try:
        declared = declared[:int(LIMIT)]
    except ValueError:
        fail(64, "--limit no numérico", preconditions)
if not declared:
    fail(20, "sin modelos declarados extraíbles (solo campos públicos)",
         preconditions + ["extracción de modelos: NO"])
preconditions.append(f"extracción de modelos declarados: {len(declared)}")
preconditions.append("herramienta --tools: probe eco(valor=42) x3 secuencial")
preconditions.append(f"pausa entre modelos: {PAUSE:g}s")
preconditions.append("stub" if STUB else "probe directo (sin secretos en salida)")

if MODE == "--declared":
    print(json.dumps({
        "current_model": current,
        "declared_count": len(declared),
        "providers": [{"provider": p["provider"],
                       "credential_declared": p["credential_declared"],
                       "models": p["models"]} for p in providers
                      if not FILTERS or p["provider"] in FILTERS],
        "apply_allowed": False,
    }, indent=2, ensure_ascii=False))
    sys.exit(0)

def stub_outcome(provider, model):
    key = f"{provider}/{model}".lower()
    if "429" in key:
        return "429", ["429"] * 3
    if "cooldown" in key:
        return "cooldown", ["cooldown"] * 3
    if "no-tool" in key:
        return "ok", ["no-tool-call"] * 3
    if "error" in key:
        return "error", ["error"] * 3
    return "ok", ["ok"] * 3

def http_post(url, api_key, payload):
    headers = {"Content-Type": "application/json", "User-Agent": "inference-matrix-declared/0.1"}
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    req = urllib.request.Request(url, data=json.dumps(payload).encode(),
                                 headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
            return resp.status, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        try:
            return e.code, e.read().decode("utf-8", "replace")
        except Exception:
            return e.code, ""
    except Exception as e:
        return None, type(e).__name__

def classify_http(code, body):
    low = (body or "").lower()
    if code == 429 or "429" in low and ("rate" in low or "limit" in low):
        return "429"
    if code in (502, 503, 504) or "cooldown" in low or "temporarily" in low or "overloaded" in low:
        return "cooldown"
    if code and code >= 400:
        return "error"
    if code is None:
        return "error"
    return "ok"

def real_probe(pcfg, model):
    base = (pcfg.get("base_url") or "").rstrip("/")
    if not base:
        return "error", ["error"] * 3
    url = base if base.endswith("/chat/completions") else base + "/chat/completions"
    code, body = http_post(url, pcfg.get("api_key"),
                           {"model": model, "max_tokens": 256,
                            "messages": [{"role": "user", "content": "Responde solo: pong"}]})
    text_status = classify_http(code, body)
    tools = []
    for _ in range(3):
        code, body = http_post(url, pcfg.get("api_key"), {
            "model": model, "max_tokens": 512,
            "messages": [{"role": "user", "content": "Usa la herramienta eco con el valor 42."}],
            "tools": [{"type": "function", "function": {
                "name": "eco", "description": "Devuelve el valor recibido",
                "parameters": {"type": "object",
                               "properties": {"valor": {"type": "integer"}},
                               "required": ["valor"]}}}]})
        st = classify_http(code, body)
        if st == "ok":
            try:
                msg = (json.loads(body).get("choices") or [{}])[0].get("message") or {}
                calls = msg.get("tool_calls") or []
                ok = False
                for c in calls:
                    fn = c.get("function") or {}
                    if fn.get("name") == "eco":
                        try:
                            args = fn.get("arguments")
                            args = json.loads(args) if isinstance(args, str) else (args or {})
                        except Exception:
                            args = {}
                        ok = ok or args.get("valor") == 42
                st = "ok" if ok else "no-tool-call"
            except Exception:
                st = "error"
        tools.append(st)
    return text_status, tools

def classify(text_status, tools):
    if "429" in tools or text_status == "429":
        return "429"
    if "cooldown" in tools or text_status == "cooldown":
        return "cooldown"
    if "no-tool-call" in tools:
        return "no-tool-call"
    if "error" in tools or text_status == "error":
        return "error"
    return "ok"

by_provider = {p["provider"]: p for p in providers}
results = []
if MODE in ("--probe", "--report"):
    for i, m in enumerate(declared):
        if i:
            time.sleep(max(0.0, PAUSE))
        if STUB:
            text_status, tools = stub_outcome(m["provider"], m["id"])
        else:
            text_status, tools = real_probe(by_provider[m["provider"]], m["id"])
        results.append({
            "provider": m["provider"], "model": m["id"], "name": m.get("name"),
            "declared": True, "credential_declared": m["credential_declared"],
            "stub": STUB, "probe_text": text_status, "probe_tools": tools,
            "classification": classify(text_status, tools),
        })

report = {
    "current_model": current,
    "probe_count": len(results),
    "declared_count": len(declared),
    "results": results,
    "stateful": False,
    "preconditions": preconditions,
    "preconditions_ok": True,
    "update_available": False,
    "risk": "low",
    "apply_allowed": False,
    "mode": MODE,
    "message": ("declared probe completado (stub, sin red)" if STUB
                else "declared probe completado"),
}

if MODE == "--report":
    lines = ["# Inference-matrix declared (T-273)", "",
             "| Proveedor | Modelo | Texto | Tools (x3) | Clasificación | Stub |",
             "|---|---|---|---|---|---|"]
    for r in results:
        lines.append(f"| {r['provider']} | {r['model']} | {r['probe_text']} | "
                     f"{', '.join(r['probe_tools'])} | {r['classification']} | "
                     f"{'sí' if r['stub'] else 'no'} |")
    table = "\n".join(lines) + "\n"
    if MD_OUT:
        with open(MD_OUT, "w") as fh:
            fh.write(table)
    else:
        sys.stderr.write(table)

print(json.dumps(report, indent=2, ensure_ascii=False))
PY
