#!/usr/bin/env bash
# ==============================================================================
# scripts/ops/inference-e2e.sh — Agent OS
# Verificación E2E de la pila de inferencia gratuita, por capas:
#   direct     APIs directas de proveedores (fuente de verdad)
#   freellmapi pasarela unificada FreeLLMAPI (/v1/models + probe auto)
#   omniroute  combos de OmniRoute (gratuito/calidad/blog/codigo)
#
# Solo lectura salvo probes mínimos de chat (max_tokens acotado), secuencial
# para no quemar cuota. Las claves se leen del entorno por NOMBRE de variable
# (inyectar con `infisical run --path=/shared -- ...`), nunca se imprimen y
# toda salida pasa por redacción. Sin secretos en el informe.
# ==============================================================================
set -euo pipefail

LAYER="all"
TARGETS=""
DRY_RUN=false
JSON_OUTPUT=false
OUTPUT=""
TIMEOUT=15
TOOLS=false
MAX_TOKENS=256

usage() {
  cat <<'EOF'
Uso: bash scripts/ops/inference-e2e.sh [opciones]

Capas:
  --layer <direct|freellmapi|omniroute|all>   Capa a probar (defecto: all)
  --targets <fichero>   Objetivos de la capa directa (JSON o YAML simple).
                        Sin él, la capa directa se marca omitida.
  --dry-run             Lista objetivos sin tocar la red.
  --tools               Probe de tool calling: envía una herramienta de
                        ejemplo y clasifica si el modelo emite una llamada
                        válida con argumentos correctos (no basta texto).
  --json                Informe en JSON (defecto: Markdown).
  -o <fichero>          Escribe el informe a fichero en vez de stdout.
  --timeout <seg>       Timeout por petición (defecto: 15).
  --max-tokens <n>      max_tokens en probes de chat/tools (defecto: 256; mínimo 256).
  -h, --help            Esta ayuda.

Entorno (inyectar con infisical run; los valores nunca se imprimen):
  FREELLMAPI_BASE_URL   Defecto: http://<nodo-inferencia>:3001/v1
  FREELLMAPI_API_KEY    Clave unificada de FreeLLMAPI.
  FREELLMAPI_SEARCH_URL Opcional: endpoint de búsqueda a sondear (POST {query}).
                        Sin él, la búsqueda queda "sin verificar".
  OMNIROUTE_BASE_URL    Defecto: http://<nodo-inferencia>:20128/v1
  OMNIROUTER_API_KEY    Clave cliente de OmniRoute.

Formato de --targets (YAML simple o JSON equivalente), sin secretos:
  - provider: ejemplo
    base_url: https://api.ejemplo.com/v1
    key_env: EJEMPLO_API_KEY
    model: modelo-gratuito-verificado
    quota_known: "1000 peticiones"      # opcional, lo declarado
    quota_period: diaria                # diaria | mensual | fecha
    quota_renews: "00:00 UTC"           # opcional, a contrastar

Ejemplo:
  infisical run --path=/shared -- bash scripts/ops/inference-e2e.sh \
    --layer all --targets .agents/config/inference-targets.yaml -o informe.md
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --layer) LAYER="$2"; shift 2 ;;
    --targets) TARGETS="$2"; shift 2 ;;
    --dry-run) DRY_RUN=true; shift ;;
    --tools) TOOLS=true; shift ;;
    --json) JSON_OUTPUT=true; shift ;;
    -o) OUTPUT="$2"; shift 2 ;;
    --timeout) TIMEOUT="$2"; shift 2 ;;
    --max-tokens) MAX_TOKENS="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Argumento desconocido: $1" >&2; usage >&2; exit 64 ;;
  esac
done

case "$LAYER" in
  direct|freellmapi|omniroute|all) ;;
  *) echo "Capa no válida: $LAYER" >&2; exit 64 ;;
esac

if [[ "$MAX_TOKENS" -lt 256 ]]; then MAX_TOKENS=256; fi

export E2E_LAYER="$LAYER" E2E_TARGETS="$TARGETS" E2E_DRY_RUN="$DRY_RUN" \
       E2E_JSON="$JSON_OUTPUT" E2E_OUTPUT="$OUTPUT" E2E_TIMEOUT="$TIMEOUT" \
       E2E_TOOLS="$TOOLS" E2E_MAX_TOKENS="$MAX_TOKENS"

python3 - <<'PYEOF'
import json, os, re, subprocess, sys, time

layer = os.environ["E2E_LAYER"]
targets_file = os.environ.get("E2E_TARGETS") or ""
dry_run = os.environ["E2E_DRY_RUN"] == "true"
as_json = os.environ["E2E_JSON"] == "true"
output = os.environ.get("E2E_OUTPUT") or ""
timeout = float(os.environ["E2E_TIMEOUT"])
tools = os.environ.get("E2E_TOOLS") == "true"
max_tokens = max(256, int(os.environ.get("E2E_MAX_TOKENS") or "256"))

# --- Redacción: ninguna clave del entorno ni patrón de token sale en claro ---
secrets = [v for k, v in os.environ.items()
           if re.search(r"(KEY|TOKEN|SECRET|PASSWORD)", k) and len(v) >= 8]

def redact(text):
    if text is None:
        return None
    text = str(text)
    for s in secrets:
        text = text.replace(s, "[REDACTED]")
    text = re.sub(r"(?i)(bearer\s+)[A-Za-z0-9._\-]+", r"\1[REDACTED]", text)
    text = re.sub(r"sk-[A-Za-z0-9_\-]{8,}", "[REDACTED]", text)
    text = re.sub(r"eyJ[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]+",
                  "[REDACTED]", text)
    return text

def mask_url(url):
    # Sin octetos reales en el informe: marcadores (T-263).
    u = re.sub(r"\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}", "***", url or "")
    return re.sub(r"(://)[^/@:]+(?::[^/@]+)?@", r"\1***@", u)

def classify(code):
    if code is None:
        return "timeout/unreachable"
    if code in (200, 201):
        return "ok"
    return {401: "auth-401", 403: "forbidden-403", 404: "not-found-404",
            410: "gone-410", 429: "rate-limit-429"}.get(
                code, "server-5xx" if code >= 500 else f"http-{code}")

def http(method, url, key=None, payload=None):
    """Devuelve (codigo, cuerpo, latencia_ms, cabeceras_cuota)."""
    cmd = ["curl", "-sS", "--max-time", str(timeout), "-X", method,
           "-D", "-", "-w", "\n%{http_code}", url]
    if payload is not None:
        cmd += ["-H", "Content-Type: application/json", "-d", json.dumps(payload)]
    if key:
        cmd += ["-H", f"Authorization: Bearer {key}"]
    start = time.time()
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout + 5)
    except subprocess.TimeoutExpired:
        return None, "timeout", int((time.time() - start) * 1000), {}
    latency = int((time.time() - start) * 1000)
    if r.returncode != 0:
        return None, redact((r.stderr.strip().splitlines() or ["sin conexión"])[-1]), latency, {}
    head, _, rest = r.stdout.partition("\r\n\r\n")
    if not rest:
        head, _, rest = r.stdout.partition("\n\n")
    body, _, code = rest.rpartition("\n")
    quota = {}
    for line in head.splitlines():
        if re.match(r"(?i)x-ratelimit|ratelimit|retry-after", line):
            k, _, v = line.partition(":")
            quota[k.strip().lower()] = redact(v.strip())
    try:
        return int(code.strip()), body, latency, quota
    except ValueError:
        return None, "respuesta sin código HTTP", latency, quota

def quota_signal(headers):
    # Normaliza cabeceras de cuota/renovación; sin señal si el proveedor
    # no expone nada (nunca se inventa un valor).
    remaining = next((v for k, v in headers.items()
                      if "remaining" in k), None)
    reset = next((v for k, v in headers.items()
                  if "reset" in k or k == "retry-after"), None)
    if remaining is None and reset is None:
        return {"remaining": None, "reset": None, "signal": "sin señal"}
    return {"remaining": remaining, "reset": reset, "signal": "cabeceras"}

def probe_target(name, base_url, key_env, model, declared=None):
    """Lista modelos y hace un probe mínimo. Nunca incluye la clave."""
    key = os.environ.get(key_env) if key_env else None
    entry = {"target": name, "base_url": mask_url(base_url),
             "key_env": key_env, "key_present": bool(key),
             "model_requested": model, "models_status": None,
             "models_count": None, "probe_status": None,
             "model_served": None, "latency_ms": None, "tools_status": None,
             "quota_headers": {}, "quota": quota_signal({}),
             "quota_declared": declared or {}, "detail": None}
    if dry_run:
        entry["models_status"] = entry["probe_status"] = "dry-run"
        entry["tools_status"] = "dry-run" if tools else None
        return entry
    base = (base_url or "").rstrip("/")
    code, body, latency, quota = http("GET", base + "/models", key)
    entry["models_status"] = classify(code)
    entry["latency_ms"] = latency
    entry["quota_headers"] = quota
    entry["quota"] = quota_signal(quota)
    if code in (200, 201):
        try:
            entry["models_count"] = len(json.loads(body).get("data", []))
        except Exception:
            entry["detail"] = "lista de modelos no parseable"
    elif code is not None:
        entry["detail"] = redact(body)[:200]
    if model and entry["models_status"] == "ok":
        code, body, latency, quota = http(
            "POST", base + "/chat/completions", key,
            {"model": model, "max_tokens": max_tokens,
             "messages": [{"role": "user",
                           "content": "Responde solo: pong"}]})
        entry["probe_status"] = classify(code)
        entry["latency_ms"] = latency
        entry["quota_headers"].update(quota)
        entry["quota"] = quota_signal(entry["quota_headers"])
        if code in (200, 201):
            try:
                entry["model_served"] = json.loads(body).get("model")
            except Exception:
                entry["detail"] = "probe con JSON inválido"
        elif code is not None:
            entry["detail"] = redact(body)[:200]
    if tools and model and entry["models_status"] == "ok":
        # Tool calling: debe emitir llamada válida con argumentos correctos.
        code, body, latency, quota = http(
            "POST", base + "/chat/completions", key,
            {"model": model, "max_tokens": max_tokens, "tool_choice": "auto",
             "messages": [{"role": "user", "content":
                           "Usa la herramienta eco con el valor 42."}],
             "tools": [{"type": "function", "function": {
                 "name": "eco", "description": "Devuelve el valor recibido",
                 "parameters": {"type": "object",
                                "properties": {"valor": {"type": "integer"}},
                                "required": ["valor"]}}}]})
        entry["quota_headers"].update(quota)
        entry["quota"] = quota_signal(entry["quota_headers"])
        if code not in (200, 201):
            entry["tools_status"] = classify(code)
            if code is not None:
                entry["detail"] = redact(body)[:200]
        else:
            try:
                msg = (json.loads(body).get("choices") or [{}])[0].get("message") or {}
                calls = msg.get("tool_calls") or []
                fn = (calls[0].get("function") or {}) if calls else {}
                args = fn.get("arguments")
                if isinstance(args, str):
                    args = json.loads(args)
                if fn.get("name") == "eco" and (args or {}).get("valor") == 42:
                    entry["tools_status"] = "ok"
                elif calls:
                    entry["tools_status"] = "bad-args"
                else:
                    entry["tools_status"] = "no-tool-call"
            except Exception:
                entry["tools_status"] = "bad-body"
    return entry

def load_targets(path):
    text = open(path, encoding="utf-8").read()
    if path.endswith(".json"):
        data = json.loads(text)
        return data if isinstance(data, list) else data.get("targets", [])
    # YAML simple: lista de mapas planos clave: valor (sin dependencias).
    targets, current = [], None
    for raw in text.splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        m = re.match(r"^\s*-\s*(\w+):\s*(.*)$", line)
        if m:
            current = {}
            targets.append(current)
            current[m.group(1)] = m.group(2).strip().strip("'\"")
            continue
        m = re.match(r"^\s+(\w+):\s*(.*)$", line)
        if m and current is not None:
            current[m.group(1)] = m.group(2).strip().strip("'\"")
    return targets

report = {"generated": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
          "dry_run": dry_run, "layers": {}}

if layer in ("direct", "all"):
    if targets_file:
        report["layers"]["direct"] = [
            probe_target(t.get("provider", "?"), t.get("base_url", ""),
                         t.get("key_env"), t.get("model"),
                         {k: t[k] for k in
                          ("quota_known", "quota_period", "quota_renews")
                          if t.get(k)})
            for t in load_targets(targets_file)]
    else:
        report["layers"]["direct"] = [{
            "target": "(sin --targets)", "models_status": "skipped",
            "probe_status": "skipped",
            "detail": "capa directa omitida: falta fichero de objetivos"}]

if layer in ("freellmapi", "all"):
    base = os.environ.get("FREELLMAPI_BASE_URL",
                          "http://<nodo-inferencia>:3001/v1")
    entries = [probe_target("freellmapi/auto", base,
                            "FREELLMAPI_API_KEY", "auto")]
    search_url = os.environ.get("FREELLMAPI_SEARCH_URL")
    search = {"target": "freellmapi/search", "models_status": None,
              "models_count": None, "model_served": None,
              "key_env": "FREELLMAPI_API_KEY",
              "key_present": bool(os.environ.get("FREELLMAPI_API_KEY")),
              "probe_status": "skipped",
              "detail": "endpoint de búsqueda sin verificar: define "
                        "FREELLMAPI_SEARCH_URL para sondearlo"}
    if search_url and not dry_run:
        code, body, latency, quota = http(
            "POST", search_url, os.environ.get("FREELLMAPI_API_KEY"),
            {"query": "ping"})
        search.update(probe_status=classify(code), latency_ms=latency,
                      quota_headers=quota,
                      detail=None if code in (200, 201)
                      else redact(body)[:200])
    elif search_url:
        search["probe_status"] = "dry-run"
    entries.append(search)
    report["layers"]["freellmapi"] = entries

if layer in ("omniroute", "all"):
    base = os.environ.get("OMNIROUTE_BASE_URL",
                          "http://<nodo-inferencia>:20128/v1")
    report["layers"]["omniroute"] = [
        probe_target(f"omniroute/{combo}", base, "OMNIROUTER_API_KEY", combo)
        for combo in ("gratuito", "calidad", "blog", "codigo")]

def entry_ok(e):
    return e.get("probe_status") in ("ok", "dry-run", "skipped") and \
        e.get("models_status") in ("ok", "dry-run", "skipped", None) and \
        e.get("tools_status") in ("ok", "dry-run", None)

all_ok = all(entry_ok(e) for entries in report["layers"].values()
             for e in entries)
report["verdict"] = "ok" if all_ok else "con-fallos"

if as_json:
    text = json.dumps(report, indent=2, ensure_ascii=False)
else:
    lines = [f"# Informe E2E de inferencia — {report['generated']}",
             "", f"Veredicto: **{report['verdict']}**"
             + (" (dry-run, sin red)" if dry_run else ""), ""]
    for name, entries in report["layers"].items():
        lines += [f"## Capa {name}", "",
                  "| Objetivo | Modelos | Probe | Herramientas | Servido | Latencia | Cuota restante | Renovación | Detalle |",
                  "|---|---|---|---|---|---|---|---|---|"]
        for e in entries:
            lines.append(
                f"| {e.get('target')} | {e.get('models_status')}"
                f"{' (' + str(e['models_count']) + ')' if e.get('models_count') is not None else ''}"
                f" | {e.get('probe_status')} | {e.get('tools_status') or '-'}"
                f" | {e.get('model_served') or '-'}"
                f" | {e.get('latency_ms') if e.get('latency_ms') is not None else '-'} ms"
                f" | {(e.get('quota') or {}).get('remaining') or 'sin señal'}"
                f" | {(e.get('quota') or {}).get('reset') or (e.get('quota_declared') or {}).get('quota_renews') or 'sin señal'}"
                f" | {e.get('detail') or '-'} |")
        lines.append("")
    lines.append("Sin valores de claves: solo nombres de variable y presencia.")
    text = "\n".join(lines)

text = redact(text)
if output:
    with open(output, "w", encoding="utf-8") as fh:
        fh.write(text + "\n")
    print(f"Informe escrito en {output} (veredicto: {report['verdict']})")
else:
    print(text)
sys.exit(0 if all_ok else 2)
PYEOF
