#!/usr/bin/env python3
"""
Limpieza determinista del selector de OpenCode: solo modelos gratuitos usables.

Fuentes (sin imprimir secretos, solo presencia/IDs):
- Selector: `opencode models` (proveedores y modelos visibles)
- Config: ~/.config/opencode/opencode.jsonc (provider/providers/disabled_providers)
- Credenciales: jsonc (apiKey presente), variables de entorno, auth.json (provider presente)
- OpenRouter: API publica /v1/models (pricing 0, context_length, tools) solo-datos
- models.dev: API publica /api.json (limit.context/output, tool_call por proveedor/modelo)
- Limites: ctx/salida models.dev > OpenRouter > catalogo del gateway; se reportan
  discrepancias frente al contexto declarado en el jsonc (sin aplicar cambios).
- Probe al gateway: captura cabeceras rate-limit/retry-after y las guarda con fecha
  en PROBE_LOG_PATH (sin valores de claves). El probe via CLI no expone cabeceras.

Gratuito si: sufijo :free, sufijo /free (router tipo openrouter/free), sufijo -free,
precio 0 en catalogo OpenRouter, o lista de verificados (freellmapi/omniroute).

Clasificacion por proveedor:
- disabled: ya en disabled_providers
- sin_credenciales: sin clave en jsonc/env/auth.json
- solo_pago: con credenciales pero sin candidatos gratuitos (no se llama a modelos de pago)
- usable: con gratuitos; con --probe exige e2e OK con tool call (ver usable_sin_probe)
- mal_configurado: credenciales presentes pero el probe falla por auth/acceso/consent
  (se conserva; accion manual del usuario, p. ej. conceder consentimientos)
- error_proveedor: con probe, ningun gratuito respondio con tool call (error literal)

Descubrimiento de gratuitos en gateways (--discover freellmapi|omniroute):
- Candidato: precio 0 en catalogo, sufijo :free//free/-free o lista de verificados;
  excluidos los ya declarados en el jsonc. En freellmapi el catalogo no trae precios:
  rige la lista de verificados (+ sufijo si apareciera).
- Con --probe-discovered: probe e2e directo al gateway (POST /chat/completions),
  secuencial con pausa: tool call real -> resultado centinela -> respuesta; solo
  supera quien devuelve el centinela tras la herramienta. Veredicto+fecha a
  /tmp/opencode-gateway-probes.jsonl y al informe/JSON.
- Solo entran en --apply los candidatos con probe tool_ok, declarados bajo su
  proveedor (seccion existente) con ID exacto, contexto de catalogo y coste 0.
  Nunca modelos de pago ni sin probe superado.

Acciones (--apply, con backup chmod 600):
- disabled_providers += proveedores no usables
- providers.<id>.models.<modelo-de-pago>.disabled = true (la whitelist NO restringe; probado)
- provider.<gateway>.models.<nuevo-gratuito-verificado> = {...} (solo --discover)
- Ocultar un modelo exige e2e de ese modelo: con --probe-paid solo se propone
  ocultar los modelos de pago cuyo probe NO devolvio tool_ok (en openrouter,
  precio > 0 en catalogo tambien es evidencia de pago).
- Deshabilitar un proveedor tambien exige fallo duro e2e en este run (probe de
  sus gratuitos o, con --probe-paid, de sus modelos); sin evidencia solo se
  reporta. Un rate-limit/cooldown/timeout/5xx NO es evidencia: el proveedor
  sigue visible para reintentar al renovar.

Uso:
  opencode-models-cleanup.py                 # --check (defecto, no toca nada)
  opencode-models-cleanup.py --check --json
  opencode-models-cleanup.py --check --probe-only openrouter   # e2e lento
  opencode-models-cleanup.py --check --discover freellmapi --discover omniroute --probe-discovered
  opencode-models-cleanup.py --apply         # backup + escribir + verificar selector
  opencode-models-cleanup.py --check --inventory-out   # foto persistida de gratuitos

Inventario persistido (--inventory-out [RUTA]):
- Escribe YAML (o JSON por extension) solo con los modelos gratuitos visibles:
  id, nombre declarado, motivo de gratuidad, contexto/salida/tools con fuente,
  precio, valores declarados y ultimo probe. Sin secretos (nunca apiKey/baseURL).
- Ruta por defecto: .agents/config/model-inventory.yaml del repo actual
  (gitignored; cada satelite la regenera al ejecutar el script).
- Un probe rate_limit/cooldown/timeout/5xx se marca temporary: el modelo sigue
  disponible, solo no respondio en esa ventana; jamas se usa para ocultarlo.

Nota: --apply reescribe el jsonc como JSON (se pierden comentarios); el backup lo preserva.
"""

import argparse
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

CONFIG_PATH = Path.home() / ".config" / "opencode" / "opencode.jsonc"
INVENTORY_REL_PATH = Path(".agents") / "config" / "model-inventory.yaml"
INVENTORY_DEFAULT = object()
AUTH_PATH = Path.home() / ".local" / "share" / "opencode" / "auth.json"
SENTINEL_PATH = Path("/tmp/opencode-probe-sentinel.txt")
SENTINEL_TOKEN = "PROBE-SENTINEL-7f3a9c-OPENCODE-E2E"
# Gateways con descubrimiento: catalogo OpenAI-compatible en su baseURL declarada.
GATEWAY_PROVIDERS = {"freellmapi", "omniroute"}
# Registro persistido de probes (XDG state; se lee tambien el legado en /tmp).
_state_base = os.environ.get("XDG_STATE_HOME") or str(Path.home() / ".local" / "share")
PROBE_LOG_PATH = Path(_state_base) / "opencode" / "opencode-gateway-probes.jsonl"
LEGACY_PROBE_LOG_PATH = Path("/tmp/opencode-gateway-probes.jsonl")

# Verificados declarados en jsonc (freellmapi/omniroute)
KNOWN_FREE: Dict[str, set] = {
    "freellmapi": {
        "auto", "auto:solo-gratuitos", "auto:default", "auto:contexto-1m",
        "auto:codigo", "auto:blog", "auto:vision", "fusion", "free-router",
        "gemini-3.8-flash", "gemini-3.7-flash", "gemini-3.6-flash",
        "gemini-3.5-flash", "gemini-3.5-flash-lite", "gemini-flash",
        "gemini-flash-lite", "gemini-3.1-flash-lite", "gemini-3.1-flash-lite-preview",
        "deepseek-v4-flash", "deepseek-v4-flash-0731", "deepseek-v4-pro",
        "deepseek-v4.1-flash", "deepseek-v3.1", "deepseek-v3.2",
        "glm-4.7-flash", "glm-5.3-flash", "glm-5.3", "glm-4.5-flash",
        "nemotron-3-ultra", "nemotron-3-ultra-550b", "nemotron-3.5-lightning",
        "nemotron-3.5-super-vl", "nemotron-3-nano-omni-30b-a3b-reasoning",
        "qwen3.8-flash", "qwen3.7-flash", "qwen3.6-flash", "qwen3.5-flash",
        "qwen3-coder", "qwen3-coder-plus", "qwen3.5-coder", "qwen3.8-27b",
        "qwen3-max", "qwen3-next-80b-a3b-instruct",
        "minimax-m3", "minimax-m3.1-flash", "minimax-m2.5", "minimax-m2.7",
        "kimi-k3", "kimi-k3-nvidia-direct",
        "mistral-medium-3.5", "mistral-nemo-12b", "mistral-small-24b",
        "llama-3.1-8b", "llama-3.1-70b", "llama-3.3-70b",
        "gemma-4-26b-a4b", "gemma-4-31b", "gemma-3-12b", "gemma-3-27b",
        "phi-4", "codestral", "codestral-latest",
        "command-r", "command-r7b", "command-a",
    },
    "omniroute": {
        "gratuito", "calidad", "blog", "codigo",
        "auto/coding:free", "auto/cheap", "auto/best-free", "auto/free", "auto:free",
        "deepseek-v4-pro", "nemotron-3-ultra-550b", "gemini-3.5-flash-lite",
        "gemma-4-31b-it", "gemma-4-31B-it", "qwen/qwen3-coder-next",
        # Rutas/alias declarados en el selector: catalogo OmniRoute con precio 0
        "cohere/command-a-03-2025", "cohere/command-r7b-12-2024",
        "freellmapi/deepseek-v4-pro", "freellmapi/gemini-3.5-flash-lite",
        "freellmapi/nemotron-3-ultra-550b",
        "huggingchat/google/gemma-4-31B-it",
        "nvidia/moonshotai/kimi-k3.1-pro-high",
        "nvidia/nvidia/nemotron-3-ultra-550b-a55b",
        "nvidia/nvidia/nemotron-3.5-lightning-30b-a3b",
        "nvidia/nvidia/nemotron-3.5-super-vl-120b-a12b",
        "nvidia/poolside/laguna-xs-2.1", "nvidia/stepfun-ai/step-5-preview",
        "openrouter/nvidia/nemotron-3-ultra-550b-a55b:free-high",
        "openrouter/nvidia/nemotron-3-ultra-550b-a55b:free-medium",
        "openrouter/nvidia/nemotron-3-ultra-550b-a55b:free-none",
        "openrouter/qwen/qwen3-coder-next", "hermes",
    },
}

ENV_KEYS: Dict[str, List[str]] = {
    "openrouter": ["OPENROUTER_API_KEY"],
    "groq": ["GROQ_API_KEY"],
    "cloudflare-ai-gateway": ["CLOUDFLARE_API_TOKEN"],
    "cloudflare-workers-ai": ["CLOUDFLARE_API_TOKEN", "CF_API_TOKEN"],
    "freellmapi": ["FREELLMAPI_API_KEY"],
    "omniroute": ["OMNIROUTE_API_KEY"],
    "opencode": [],
}


def read_jsonc(path: Path) -> Dict[str, Any]:
    text = path.read_text()
    lines, in_block = [], False
    for line in text.split("\n"):
        s = line
        if in_block:
            if "*/" in s:
                s = s[s.index("*/") + 2:]
                in_block = False
            else:
                continue
        if "/*" in s:
            if "*/" in s:
                s = s[: s.index("/*")] + s[s.index("*/") + 2:]
            else:
                s = s[: s.index("/*")]
                in_block = True
        if "//" in s and "http" not in s:
            s = s[: s.index("//")]
        lines.append(s)
    cleaned = re.sub(r",(\s*[}\]])", r"\1", "\n".join(lines))
    return json.loads(cleaned)


def selector_providers() -> Dict[str, List[str]]:
    """{provider: [model_id_sin_prefijo]} desde `opencode models`."""
    out = subprocess.run(["opencode", "models"], capture_output=True, text=True, timeout=60).stdout
    providers: Dict[str, List[str]] = {}
    for line in out.splitlines():
        line = line.strip()
        if not line or "/" not in line:
            continue
        provider, model = line.split("/", 1)
        providers.setdefault(provider, []).append(model)
    return providers


def auth_providers() -> set:
    if not AUTH_PATH.exists():
        return set()
    try:
        return set(json.loads(AUTH_PATH.read_text()).keys())
    except Exception:
        return set()


DB_PATH = Path.home() / ".local" / "share" / "opencode" / "opencode.db"


def db_credential_providers() -> set:
    """Provider ids con credencial en la DB de OpenCode (solo presencia, sin valores)."""
    if not DB_PATH.exists():
        return set()
    try:
        con = sqlite3.connect(f"file:{DB_PATH}?mode=ro", uri=True)
        rows = con.execute("SELECT integration_id FROM credential").fetchall()
        con.close()
        return {str(r[0]) for r in rows if r[0]}
    except Exception:
        return set()


def credential_sources(provider: str, cfg: Dict[str, Any], auth: set, db_creds: set) -> List[str]:
    srcs = []
    for section in ("provider", "providers"):
        opts = cfg.get(section, {}).get(provider, {}).get("options", {})
        if opts.get("apiKey"):
            srcs.append(f"{section}.options.apiKey")
    for var in ENV_KEYS.get(provider, []):
        if os.environ.get(var):
            srcs.append(f"env:{var}")
    if provider in auth:
        srcs.append("auth.json")
    if provider in db_creds:
        srcs.append("db:credential")
    return srcs


def openrouter_catalog() -> Dict[str, Dict[str, Any]]:
    """id -> {context_length, output_length, precio0, tools, architecture, capabilities, supported_parameters}. Falla en silencio."""
    try:
        req = urllib.request.Request(
            "https://openrouter.ai/api/v1/models", headers={"User-Agent": "opencode-cleanup/2.0"}
        )
        data = json.loads(urllib.request.urlopen(req, timeout=20).read())
    except Exception:
        return {}
    out = {}
    for m in data.get("data", []):
        p = m.get("pricing", {}) or {}
        precio0 = str(p.get("prompt")) in ("0", "0.0") and str(p.get("completion")) in ("0", "0.0")
        pricing = {k: p[k] for k in ("prompt", "completion", "request", "image") if k in p} or None
        out[m["id"]] = {
            "context_length": m.get("context_length"),
            "output_length": (m.get("top_provider") or {}).get("max_completion_tokens"),
            "precio0": precio0,
            "tools": "tools" in (m.get("supported_parameters") or []),
            "pricing": pricing,
            "architecture": m.get("architecture"),
            "capabilities": m.get("capabilities"),
            "supported_parameters": m.get("supported_parameters"),
        }
    return out


def models_dev_catalog() -> Dict[str, Dict[str, Dict[str, Any]]]:
    """{provider: {model_id: {context, output, tools}}} desde models.dev/api.json.

    freellmapi/omniroute no existen en models.dev -> quedan sin datos (s/d).
    Falla en silencio (degradacion offline).
    """
    try:
        req = urllib.request.Request(
            "https://models.dev/api.json", headers={"User-Agent": "opencode-cleanup/2.0"})
        data = json.loads(urllib.request.urlopen(req, timeout=20).read())
    except Exception:
        return {}
    out: Dict[str, Dict[str, Dict[str, Any]]] = {}
    if not isinstance(data, dict):
        return out
    for pid, pdata in data.items():
        if not isinstance(pdata, dict):
            continue
        models = pdata.get("models") or {}
        if isinstance(models, list):
            models = {m.get("id"): m for m in models if isinstance(m, dict) and m.get("id")}
        if not isinstance(models, dict):
            continue
        entry: Dict[str, Dict[str, Any]] = {}
        for mid, m in models.items():
            if not isinstance(m, dict):
                continue
            limit = m.get("limit") or {}
            entry[mid] = {
                "context": limit.get("context"),
                "output": limit.get("output"),
                "tools": m.get("tool_call"),
                "cost": m.get("cost") if isinstance(m.get("cost"), dict) else None,
            }
        if entry:
            out[pid] = entry
    return out


def declared_context(cfg: Dict[str, Any], provider: str, model_id: str) -> Optional[int]:
    """limit.context declarado en el jsonc para el modelo (cualquier seccion)."""
    _, pcfg = provider_section(cfg, provider)
    candidates = []
    if pcfg is not None:
        candidates.append(pcfg)
    extra = cfg.get("providers", {}).get(provider)
    if isinstance(extra, dict) and extra is not pcfg:
        candidates.append(extra)
    for pc in candidates:
        entry = (pc.get("models") or {}).get(model_id)
        if isinstance(entry, dict):
            ctx = (entry.get("limit") or {}).get("context")
            if isinstance(ctx, (int, float)) and ctx:
                return int(ctx)
    return None


def latest_probe_records() -> Dict[Tuple[str, str], Dict[str, Any]]:
    """{(provider, model): ultimo registro} desde el fichero de estado de probes.

    Lee primero el legado en /tmp (si existe) y despues el persistido: gana el mas nuevo.
    """
    out: Dict[Tuple[str, str], Dict[str, Any]] = {}
    paths = [LEGACY_PROBE_LOG_PATH, PROBE_LOG_PATH]
    if LEGACY_PROBE_LOG_PATH == PROBE_LOG_PATH:
        paths = [PROBE_LOG_PATH]
    for path in paths:
        try:
            lines = path.read_text().splitlines()
        except OSError:
            continue
        for line in lines:
            line = line.strip()
            if not line:
                continue
            try:
                rec = json.loads(line)
            except Exception:
                continue
            if rec.get("provider") and rec.get("model"):
                out[(str(rec["provider"]), str(rec["model"]))] = rec
    return out


def probe_age_days(rec: Dict[str, Any]) -> Optional[float]:
    try:
        epoch = time.mktime(time.strptime(rec.get("date") or "", "%Y-%m-%dT%H:%M:%S"))
    except (ValueError, OverflowError):
        return None
    return (time.time() - epoch) / 86400.0


def is_transient_probe(res: Dict[str, Any]) -> bool:
    """Fallo transitorio reintentable (nunca 429/401/404: no insistir)."""
    if res.get("status") == "tool_ok":
        return False
    err = (res.get("error") or "").lower()
    if "429" in err or "401" in err or "403" in err or "404" in err:
        return False
    return (res.get("status") == "timeout"
            or bool(re.search(r"\b(502|503|504)\b|timed out|timeout|circuit breaker|"
                              r"temporarily|overloaded|upstream", err)))


def probe_temporary_reason(rec: Optional[Dict[str, Any]]) -> Optional[str]:
    """Motivo temporal de un probe fallido: el modelo sigue disponible, no ahora.

    Rate-limit/cooldown/timeout/5xx no son evidencia de que el modelo no sirva;
    solo indican que la prueba choco con una ventana de limitacion. Nunca se
    usa este estado para ocultar o deshabilitar un modelo.
    """
    if not rec or rec.get("status") == "tool_ok":
        return None
    err = (rec.get("error") or "").lower()
    if ("429" in err or "rate limit" in err or "too many requests" in err
            or "free usage limit" in err
            or "paused by provider free limits" in err):
        return "rate_limit"
    if rec.get("rate_limit"):
        return "rate_limit"
    if "cooldown" in err or "cool down" in err or "cooling down" in err:
        return "cooldown"
    if "timeout" in err or "timed out" in err:
        return "timeout"
    if re.search(r"\b(502|503|504)\b|overloaded|temporarily|upstream", err):
        return "upstream"
    return None


def probes_all_hard_fail(probes: Dict[str, Dict[str, Any]]) -> bool:
    """True solo si todos los probes fallaron por causa NO temporal.

    Un rate-limit/cooldown/timeout/5xx nunca cuenta como evidencia para
    deshabilitar un proveedor o modelo: puede volver al renovar la ventana.
    """
    return bool(probes) and all(
        p.get("status") != "tool_ok" and probe_temporary_reason(p) is None
        for p in probes.values())


def rate_summary(rl: Optional[Dict[str, Any]]) -> str:
    if not rl:
        return "-"
    keys = ["retry-after", "x-ratelimit-limit-requests", "x-ratelimit-remaining-requests",
            "x-ratelimit-limit-tokens", "x-ratelimit-remaining-tokens",
            "x-ratelimit-reset-requests", "x-ratelimit-reset-tokens",
            "ratelimit-limit", "ratelimit-remaining", "ratelimit-reset"]
    parts = [f"{k}={rl[k]}" for k in keys if k in rl]
    parts += [f"{k}={v}" for k, v in rl.items() if k not in keys]
    return "; ".join(parts)[:140] or "-"


def has_hard_failure(probes: Dict[str, Dict[str, Any]]) -> bool:
    """True si hay fallos y ninguno es temporal (todos los fallos son duros).

    Un 429/cooldown/timeout no autoriza a deshabilitar un proveedor ni a
    ocultar un modelo: puede volver al renovar la ventana. Solo auth/acceso/
    consentimiento o una respuesta incompleta cuentan como evidencia.
    """
    if not probes:
        return False
    if any(p.get("status") == "tool_ok" for p in probes.values()):
        return False
    return all(probe_temporary_reason(p) is None for p in probes.values())


def classify_provider(provider: str, disabled_now: List[str],
                      probes: Dict[str, Any], creds: List[str], free: List[Any]) -> str:
    """Clasificacion de un proveedor. El probe manda sobre la deteccion estatica."""
    if provider in disabled_now:
        return "disabled"
    if probes:
        if any(p["status"] == "tool_ok" for p in probes.values()):
            return "usable"
        errs = " ".join((p.get("error") or "") for p in probes.values()).lower()
        authish = any(k in errs for k in (
            "token", "access", "consent", "unauthorized", "api key",
            "apikey", "account", "permission", "forbidden",
            "usage limit", "subscribe",
        ))
        if authish:
            return "mal_configurado" if creds else "sin_credenciales"
        return "error_proveedor"
    if not creds:
        return "sin_credenciales"
    if not free:
        return "solo_pago"
    return "usable_sin_probe"


def eligible_from_log(cands: List[Dict[str, Any]],
                      latest_logs: Dict[Tuple[str, str], Dict[str, Any]],
                      provider: str, max_age_days: float) -> List[Dict[str, Any]]:
    """Candidatos con veredicto tool_ok en el registro y no caducado (TTL)."""
    out = []
    for cand in cands:
        rec = latest_logs.get((provider, cand["id"])) or {}
        if rec.get("status") != "tool_ok":
            continue
        age = probe_age_days(rec)
        if age is not None and age > max_age_days:
            continue  # veredicto caducado: reprobar antes de declarar
        out.append(cand)
    return out


def free_reason(provider: str, model_id: str, or_cat: Dict[str, Any]) -> Optional[str]:
    if model_id in KNOWN_FREE.get(provider, set()):
        return "verificado"
    if provider == "openrouter":
        info = or_cat.get(model_id)
        if info and info["precio0"]:
            return "precio0"
    if model_id.endswith(":free"):
        return "sufijo-:free"
    if model_id.endswith("/free"):
        return "router-/free"
    if model_id.endswith("-free"):
        return "sufijo--free"
    return None


def probe_e2e(provider: str, model_id: str, timeout: int = 150) -> Dict[str, Any]:
    """E2E real via stack OpenCode: debe leer el centinela con la herramienta read."""
    prompt = (
        "Use the read tool to read the file /tmp/opencode-probe-sentinel.txt "
        "and then reply with ONLY the exact content of that file, nothing else."
    )
    stamp = time.strftime("%Y-%m-%dT%H:%M:%S")
    try:
        r = subprocess.run(
            ["opencode", "run", "-m", f"{provider}/{model_id}", prompt],
            capture_output=True, text=True, timeout=timeout,
        )
        raw = (r.stdout or "") + (r.stderr or "")
    except subprocess.TimeoutExpired:
        return {"status": "timeout", "error": f"timeout {timeout}s",
                "date": time.strftime("%Y-%m-%dT%H:%M:%S"), "rate_limit": None}
    clean = re.sub(r"\x1b\[[0-9;]*m", "", raw)
    # Sin cabeceras HTTP: el probe via CLI de OpenCode no las expone (rate_limit=None).
    if SENTINEL_TOKEN in clean:
        return {"status": "tool_ok", "error": None, "date": stamp, "rate_limit": None}
    clean_lower = clean.lower()
    # Rate limit indicators
    rate_limit_indicators = [
        "rate limit exceeded", "free-models-per-day", "free usage limit reached",
        "too many requests", "429", "paused by provider free limits"
    ]
    if any(ind in clean_lower for ind in rate_limit_indicators):
        err_line = next((l.strip() for l in clean.splitlines() if "rror" in l), "")
        return {"status": "rate_limit", "error": err_line[:200] or clean[:200],
                "date": stamp, "rate_limit": None}
    # Cooldown indicators
    cooldown_indicators = [
        "cooldown", "upstream stalled", "empty_completion", "502", "503", "504"
    ]
    if any(ind in clean_lower for ind in cooldown_indicators):
        err_line = next((l.strip() for l in clean.splitlines() if "rror" in l), "")
        return {"status": "cooldown", "error": err_line[:200] or clean[:200],
                "date": stamp, "rate_limit": None}
    err_line = next((l.strip() for l in clean.splitlines() if "rror" in l), "")
    return {"status": "fallo", "error": err_line[:200] or f"sin centinela (rc={r.returncode})",
            "date": stamp, "rate_limit": None}


def existing_disabled_models(cfg: Dict[str, Any], provider: str) -> set:
    """IDs con disabled:true en provider Y providers (ambas secciones)."""
    hidden = set()
    for sec in ("provider", "providers"):
        models = (cfg.get(sec) or {}).get(provider, {}).get("models", {})
        hidden |= {mid for mid, e in models.items()
                   if isinstance(e, dict) and e.get("disabled") is True}
    return hidden


def provider_section(cfg: Dict[str, Any], provider: str) -> Tuple[Optional[str], Optional[Dict[str, Any]]]:
    """(seccion, pcfg) donde vive el proveedor; singular si existe, si no plural."""
    for sec in ("provider", "providers"):
        pcfg = cfg.get(sec, {}).get(provider)
        if isinstance(pcfg, dict):
            return sec, pcfg
    return None, None


def is_zero_price(item: Dict[str, Any]) -> bool:
    if item.get("is_free") is True or item.get("free") is True:
        return True
    for key in ("pricing", "cost", "price"):
        v = item.get(key)
        if isinstance(v, dict) and v:
            vals = []
            for x in v.values():
                try:
                    vals.append(float(str(x).replace("$", "") or 0))
                except (TypeError, ValueError):
                    continue
            if vals and all(x == 0 for x in vals):
                return True
        elif isinstance(v, (int, float)) and v == 0:
            return True
    return False


def suffix_free_reason(model_id: str) -> Optional[str]:
    low = model_id.lower()
    if low.endswith(":free"):
        return "sufijo-:free"
    if low.endswith("/free"):
        return "router-/free"
    if low.endswith("-free"):
        return "sufijo--free"
    return None


def catalog_context(item: Dict[str, Any]) -> Optional[int]:
    for key in ("context_length", "context_window", "max_context_window",
                "max_input_tokens", "context"):
        v = item.get(key)
        if isinstance(v, (int, float)) and v:
            return int(v)
    return None


def gateway_catalog(pcfg: Dict[str, Any]) -> List[Dict[str, Any]]:
    """GET {baseURL}/models del gateway. Errores -> [] (solo se reportan)."""
    opts = pcfg.get("options", {}) or {}
    base = (opts.get("baseURL") or "").rstrip("/")
    if not base:
        return []
    url = base if base.endswith("/models") else base + "/models"
    headers = {"User-Agent": "opencode-cleanup/2.0"}
    if opts.get("apiKey"):
        headers["Authorization"] = f"Bearer {opts['apiKey']}"
    try:
        data = json.loads(urllib.request.urlopen(
            urllib.request.Request(url, headers=headers), timeout=30).read())
    except Exception:
        return []
    items = data.get("data", data if isinstance(data, list) else [])
    return [i for i in items if isinstance(i, dict) and (i.get("id") or i.get("name"))]


def discover_candidates(provider: str, cfg: Dict[str, Any]) -> Tuple[Optional[str], Dict[str, Any], List[Dict[str, Any]]]:
    """Candidatos gratuitos no declarados del catalogo del gateway."""
    sec, pcfg = provider_section(cfg, provider)
    if pcfg is None:
        return None, {}, []
    declared = set((pcfg.get("models") or {}).keys())
    cands: List[Dict[str, Any]] = []
    for item in gateway_catalog(pcfg):
        mid = item.get("id") or item.get("name") or ""
        if not mid or mid in declared:
            continue
        if item.get("available") is False:
            continue
        if mid in KNOWN_FREE.get(provider, set()):
            reason = "verificado"
        elif is_zero_price(item):
            reason = "precio0"
        else:
            reason = suffix_free_reason(mid)
        if not reason:
            continue
        cands.append({
            "id": mid,
            "reason": reason,
            "context_length": catalog_context(item),
            "name": item.get("name"),
            "probe": None,
        })
    cands.sort(key=lambda c: c["id"])
    return sec, pcfg, cands


def _rate_headers(headers_obj: Any) -> Dict[str, str]:
    """Cabeceras rate-limit/retry-after (claves en minuscula). Sin secretos."""
    out: Dict[str, str] = {}
    if headers_obj is None:
        return out
    try:
        items = headers_obj.items()
    except Exception:
        return out
    for k, v in items:
        lk = str(k).lower()
        if lk == "retry-after" or "ratelimit" in lk.replace("-", "") or "rate-limit" in lk:
            out[lk] = str(v)[:80]
    return out


def _gateway_post(url: str, api_key: Optional[str], payload: Dict[str, Any],
                    timeout: int) -> Tuple[Optional[Dict[str, Any]], Optional[str], Dict[str, str]]:
    headers = {"Content-Type": "application/json", "User-Agent": "opencode-cleanup/2.0"}
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    req = urllib.request.Request(
        url, data=json.dumps(payload).encode(), headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read()), None, _rate_headers(getattr(resp, "headers", None))
    except urllib.error.HTTPError as e:
        rl = _rate_headers(getattr(e, "headers", None))
        try:
            body = e.read().decode("utf-8", "replace")
        except Exception:
            body = ""
        try:
            detail = (json.loads(body).get("error") or {}).get("message") or body
        except Exception:
            detail = body
        return None, f"HTTP {e.code}: {str(detail).strip()[:200]}", rl
    except Exception as e:  # timeout/red: fallo del candidato, no del run
        return None, f"{type(e).__name__}: {str(e)[:160]}", {}


def _message_content(resp: Dict[str, Any]) -> str:
    try:
        msg = (resp.get("choices") or [{}])[0].get("message") or {}
        content = msg.get("content")
        if isinstance(content, str):
            return content
        if isinstance(content, list):
            return " ".join(str(p.get("text", "")) for p in content if isinstance(p, dict))
    except Exception:
        pass
    return ""


def probe_gateway(base_url: str, api_key: Optional[str], model_id: str,
                  timeout: int = 45) -> Dict[str, Any]:
    """E2E directo al gateway: tool call real (2 pasos) y respuesta con el centinela.

    Paso 1: pide llamar a `read` sobre el fichero centinela.
    Paso 2: entrega el resultado de la herramienta y exige el centinela exacto.
    """
    base = base_url.rstrip("/")
    url = base if base.endswith("/chat/completions") else base + "/chat/completions"
    tools = [{
        "type": "function",
        "function": {
            "name": "read",
            "description": "Read a text file from disk",
            "parameters": {
                "type": "object",
                "properties": {"path": {"type": "string"}},
                "required": ["path"],
            },
        },
    }]
    prompt = (
        "Use the read tool exactly once to read the file "
        "/tmp/opencode-probe-sentinel.txt "
        "and then reply with ONLY the exact content of that file, nothing else."
    )
    payload = {
        "model": model_id,
        "messages": [{"role": "user", "content": prompt}],
        "tools": tools,
        "tool_choice": "auto",
        "temperature": 0,
        # 512/1024: los modelos de razonamiento queman presupuesto pensando;
        # con 64 el paso 2 se truncaba en el thinking (falso negativo).
        "max_tokens": 512,
    }
    stamp = time.strftime("%Y-%m-%dT%H:%M:%S")
    resp, err, rl = _gateway_post(url, api_key, payload, timeout)
    if err:
        return {"status": "fallo", "error": err, "date": stamp, "tool": None,
                "rate_limit": rl or None, "served_model": None}
    served = resp.get("model")
    msg = ((resp.get("choices") or [{}])[0].get("message") or {})
    tool_calls = msg.get("tool_calls") or []
    call = None
    for tc in tool_calls:
        fn = (tc or {}).get("function") or {}
        args = fn.get("arguments")
        args_s = args if isinstance(args, str) else json.dumps(args or {})
        if str(SENTINEL_PATH) in args_s:
            call = tc
            break
    if call is None:
        content = _message_content(resp)
        if SENTINEL_TOKEN in content:
            return {"status": "fallo", "error": "centinela sin tool call",
                    "date": stamp, "tool": None, "rate_limit": rl or None,
                    "served_model": served}
        return {"status": "fallo",
                "error": f"sin tool_call al centinela: {content.strip()[:160]!r}",
                "date": stamp, "tool": None, "rate_limit": rl or None,
                "served_model": served}
    fn = call.get("function") or {}
    messages = [
        {"role": "user", "content": prompt},
        {"role": "assistant", "content": msg.get("content") or "",
         "tool_calls": tool_calls},
        {"role": "tool", "tool_call_id": call.get("id") or "",
         "content": SENTINEL_TOKEN},
        {"role": "user", "content": "Reply with ONLY the exact content returned by the tool, nothing else."},
    ]
    resp2, err2, rl2 = _gateway_post(url, api_key, {
        "model": model_id, "messages": messages, "temperature": 0, "max_tokens": 1024,
    }, timeout)
    rl.update(rl2)
    if err2:
        return {"status": "fallo", "error": f"paso2: {err2}", "date": stamp,
                "tool": fn.get("name"), "rate_limit": rl or None, "served_model": served}
    served2 = resp2.get("model") or served
    if SENTINEL_TOKEN in _message_content(resp2):
        return {"status": "tool_ok", "error": None, "date": stamp,
                "tool": fn.get("name"), "rate_limit": rl or None, "served_model": served2}
    return {"status": "fallo", "error": "paso2 sin centinela en respuesta",
            "date": stamp, "tool": fn.get("name"), "rate_limit": rl or None,
            "served_model": served2}


def append_probe_log(record: Dict[str, Any]) -> None:
    try:
        PROBE_LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
        with PROBE_LOG_PATH.open("a") as fh:
            fh.write(json.dumps(record, ensure_ascii=False) + "\n")
    except OSError:
        pass


def lookup_catalog_context(provider: str, model_id: str,
                           dev_cat: Dict[str, Dict[str, Dict[str, Any]]],
                           or_cat: Dict[str, Any],
                           gw_ctx: Dict[str, Dict[str, Optional[int]]]
                           ) -> Tuple[Optional[int], str]:
    """Contexto de catalogo para un modelo: models.dev (exacto o sufijo unico)
    > OpenRouter > catalogo del gateway. Devuelve (ctx, fuente)."""
    exact = dev_cat.get(provider, {}).get(model_id, {})
    if exact.get("context"):
        return int(exact["context"]), f"models.dev:{provider}"
    # Fuzzy: el ID puede llevar prefijos de gateway (p. ej. omniroute
    # "nvidia/moonshotai/kimi..."); se prueban tambien sus sufijos por segmentos.
    # Si el primer segmento es un proveedor models.dev, se restringe a el primero.
    parts = model_id.split("/")
    keys = ["/".join(parts[i:]) for i in range(len(parts))]

    def collect(pid_filter=None):
        ms = []
        for pid, models in dev_cat.items():
            if pid_filter and pid != pid_filter:
                continue
            for dm, info in models.items():
                if not info.get("context"):
                    continue
                if any(dm == k or dm.endswith("/" + k) for k in keys):
                    ms.append((pid, int(info["context"])))
        return ms

    pref = parts[0] if len(parts) > 1 and parts[0] in dev_cat else None
    if pref:
        pm = collect(pref)
        if pm and len({c for _, c in pm}) == 1:
            return pm[0][1], f"models.dev:{pref}"
    matches = collect()
    if matches:
        distinct = sorted({c for _, c in matches})
        if len(distinct) == 1:
            srcs = ",".join(sorted({p for p, _ in matches}))
            return distinct[0], f"models.dev:{srcs}"
        return None, "ambiguo models.dev: " + ", ".join(
            f"{p}={c}" for p, c in sorted(matches)[:4])
    if provider == "openrouter" and or_cat.get(model_id, {}).get("context_length"):
        return int(or_cat[model_id]["context_length"]), "openrouter"
    gwc = gw_ctx.get(provider, {}).get(model_id)
    if gwc:
        return int(gwc), "gateway"
    return None, "sin dato en catalogos"


def estimated_context_models(cfg: Dict[str, Any]) -> List[Tuple[str, str, str, Dict[str, Any]]]:
    """[(seccion, provider, model_id, entry)] con nombre marcado '(contexto estimado)'."""
    out = []
    for sec in ("provider", "providers"):
        for prov, pcfg in (cfg.get(sec) or {}).items():
            if not isinstance(pcfg, dict):
                continue
            for mid, entry in (pcfg.get("models") or {}).items():
                if isinstance(entry, dict) and "contexto estimado" in str(entry.get("name") or ""):
                    out.append((sec, prov, mid, entry))
    return sorted(out, key=lambda t: (t[1], t[2]))


def run_fix_contexts(cfg: Dict[str, Any], dev_cat: Dict[str, Dict[str, Dict[str, Any]]],
                     or_cat: Dict[str, Any],
                     gw_ctx: Dict[str, Dict[str, Optional[int]]],
                     approve: set) -> int:
    """Corrige contextos estimados con aprobacion por modelo (TTY o --approve-contexts)."""
    rows = estimated_context_models(cfg)
    print("CONTEXTOS ESTIMADOS — propuesta de correccion por modelo:")
    proposals = []
    for sec, prov, mid, entry in rows:
        cur = (entry.get("limit") or {}).get("context")
        new, src = lookup_catalog_context(prov, mid, dev_cat, or_cat, gw_ctx)
        proposals.append((sec, prov, mid, entry, cur, new, src))
        if new and new != cur:
            print(f"  {prov}/{mid} declarado={cur} -> propuesto={new} ({src})")
        elif new:
            print(f"  {prov}/{mid} declarado={cur} (catalogo confirma: {new}, {src})")
        else:
            print(f"  {prov}/{mid} declarado={cur} -> SIN DATO ({src})")
    applied = []
    for sec, prov, mid, entry, cur, new, src in proposals:
        if not new or new == cur:
            continue
        key = f"{prov}/{mid}"
        if key in approve:
            yes = True
        elif sys.stdin.isatty():
            ans = input(f"Aplicar {key}: {cur} -> {new} ({src})? [s/N] ")
            yes = ans.strip().lower() in ("s", "si", "sí", "y", "yes")
        else:
            yes = False
        if yes:
            entry.setdefault("limit", {})["context"] = new
            entry["name"] = str(entry.get("name") or "").replace(" (contexto estimado)", "")
            applied.append(key)
    if not applied:
        print("[FIX-CONTEXTS] Sin aprobaciones por modelo: config intacta.")
        return 0
    ts = time.strftime("%Y%m%d-%H%M%S")
    backup = CONFIG_PATH.with_name(f"opencode.jsonc.backup-{ts}")
    shutil.copy2(CONFIG_PATH, backup)
    os.chmod(backup, 0o600)
    CONFIG_PATH.write_text(json.dumps(cfg, indent=2, ensure_ascii=False) + "\n")
    os.chmod(CONFIG_PATH, 0o600)
    print(f"[FIX-CONTEXTS] backup={backup} aplicados: {applied}")
    return 0


def default_inventory_path() -> Path:
    """Inventario local del repo actual (git root); cwd si no hay git."""
    try:
        root = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, timeout=5,
        )
        if root.returncode == 0 and root.stdout.strip():
            return Path(root.stdout.strip()) / INVENTORY_REL_PATH
    except (OSError, subprocess.SubprocessError):
        pass
    return Path.cwd() / INVENTORY_REL_PATH


def _extract_modalities(prov: str, mid: str,
                       or_cat: Dict[str, Any],
                       gw_mods: Dict[str, Dict[str, Any]]) -> Optional[List[str]]:
    """Extrae modalities normalizadas (minúsculas) desde fuentes disponibles.
    Orden: OpenRouter architecture.input_modalities > gateway catalog input_modalities/modalities > heurística vision > None.
    """
    # OpenRouter
    if prov == "openrouter":
        arch = or_cat.get(mid, {}).get("architecture") or {}
        mods = arch.get("input_modalities")
        if isinstance(mods, list) and mods:
            return [str(m).lower() for m in mods if isinstance(m, str)]
    # Gateway catalog (freellmapi/omniroute)
    gw = gw_mods.get(prov, {}).get(mid)
    if isinstance(gw, dict):
        for key in ("input_modalities", "modalities"):
            mods = gw.get(key)
            if isinstance(mods, list) and mods:
                return [str(m).lower() for m in mods if isinstance(m, str)]
    # Heurística: si el id contiene "vision" -> text + image
    if "vision" in mid.lower():
        return ["text", "image"]
    # Sin fuente explícita ni heurística: desconocido
    return None


def _extract_reasoning(prov: str, mid: str,
                      or_cat: Dict[str, Any],
                      gw_mods: Dict[str, Dict[str, Any]]) -> Optional[bool]:
    """Extrae si el modelo soporta reasoning (capabilities.reasoning o supported_parameters incluye reasoning)."""
    # OpenRouter
    if prov == "openrouter":
        info = or_cat.get(mid, {})
        caps = info.get("capabilities") or {}
        if caps.get("reasoning") is True:
            return True
        sp = info.get("supported_parameters") or []
        if isinstance(sp, list) and "reasoning" in sp:
            return True
        return False
    # Gateway catalog
    gw = gw_mods.get(prov, {}).get(mid)
    if isinstance(gw, dict):
        caps = gw.get("capabilities") or {}
        if caps.get("reasoning") is True:
            return True
        sp = gw.get("supported_parameters") or []
        if isinstance(sp, list) and "reasoning" in sp:
            return True
        return False
    return None


def write_inventory(path: Path, results: List[Dict[str, Any]],
                    selector: Dict[str, List[str]], cfg: Dict[str, Any],
                    latest_logs: Dict[Tuple[str, str], Dict[str, Any]],
                    or_cat: Dict[str, Any],
                    dev_cat: Dict[str, Dict[str, Dict[str, Any]]],
                    gw_ctx: Dict[str, Dict[str, Optional[int]]],
                    discovery_results: Optional[List[Dict[str, Any]]] = None) -> Path:
    """Inventario persistido SOLO de modelos gratuitos visibles.

    Fuentes: selector (`opencode models`), catalogs (models.dev > OpenRouter >
    gateway), jsonc (nombre/contexto declarado) y registro de probes.
    Un probe rate_limit/cooldown/timeout/5xx se marca `temporary`: el modelo
    sigue disponible, solo no respondio en la ventana de la prueba; nunca se
    usa como evidencia para ocultarlo. YAML si la extension es .yaml/.yml y
    PyYAML esta disponible; si no, JSON. Sin secretos: nunca incluye apiKey
    ni baseURL.
    """
    ts = time.strftime("%Y-%m-%dT%H:%M:%S")
    providers: Dict[str, Any] = {}
    total_visible = 0
    total_free = 0
    # Construir gw_mods para lookup de modalities/reasoning desde catalogos de gateway
    gw_mods: Dict[str, Dict[str, Dict[str, Any]]] = {}
    for gp in sorted({"freellmapi", "omniroute"} & set(selector)):
        _, gpcfg = provider_section(cfg, gp)
        if gpcfg is not None:
            gw_mods[gp] = {
                (it.get("id") or it.get("name")): it
                for it in gateway_catalog(gpcfg)
                if (it.get("id") or it.get("name"))
            }
    for r in results:
        prov = r["provider"]
        models = selector[prov]
        total_visible += len(models)
        _, pcfg = provider_section(cfg, prov)
        declared = (pcfg or {}).get("models") or {}
        # Modelos ocultos de pago declarados (provider y providers)
        hidden = existing_disabled_models(cfg, prov)
        entries = []
        for mid in models:
            reason = free_reason(prov, mid, or_cat)
            if not reason:
                continue  # solo gratuitos: un modelo de pago no es usable sin pago
            dv = dev_cat.get(prov, {}).get(mid, {})
            info = or_cat.get(mid, {}) if prov == "openrouter" else {}
            gwc = gw_ctx.get(prov, {}).get(mid)
            if dv.get("context"):
                ctx, ctx_src = dv["context"], "models.dev"
            elif info.get("context_length"):
                ctx, ctx_src = info["context_length"], "openrouter"
            elif gwc:
                ctx, ctx_src = gwc, "gateway"
            else:
                ctx, ctx_src = None, None
            decl = declared.get(mid) if isinstance(declared.get(mid), dict) else {}
            decl_limit = decl.get("limit") if isinstance(decl.get("limit"), dict) else {}
            probe = latest_logs.get((prov, mid))
            age = probe_age_days(probe) if probe else None
            modalities = _extract_modalities(prov, mid, or_cat, gw_mods)
            reasoning = _extract_reasoning(prov, mid, or_cat, gw_mods)
            entries.append({
                "id": mid,
                "name": decl.get("name"),
                "free_reason": reason,
                "context": ctx,
                "context_source": ctx_src,
                "output": dv.get("output") or info.get("output_length"),
                "tools": dv.get("tools") if dv.get("tools") is not None else info.get("tools"),
                "declared_context": declared_context(cfg, prov, mid),
                "declared_output": decl_limit.get("output"),
                "declared_tools": decl.get("tool_call"),
                "pricing": dv.get("cost") or info.get("pricing"),
                "modalities": modalities,
                "reasoning": reasoning,
                "probe": ({
                    "status": probe.get("status"),
                    "date": probe.get("date"),
                    "age_days": round(age, 1) if age is not None else None,
                    "rate_limit": probe.get("rate_limit"),
                    "served_model": probe.get("served_model"),
                    "temporary": probe_temporary_reason(probe),
                } if probe else None),
            })
        total_free += len(entries)
        providers[prov] = {
            "classification": r["classification"],
            "credentials": r["credentials"],
            "models_visible": len(models),
            "models_free": len(entries),
            "models_hidden": len(hidden),
            "models": entries,
        }
    data = {
        "generated_at": ts,
        "generated_by": "scripts/ops/opencode-models-cleanup.py --inventory-out",
        "notes": [
            "solo modelos gratuitos visibles; los de pago no son usables sin pago",
            "probe.temporary != no disponible: rate-limit/cooldown/timeout/5xx se reintentan",
        ],
        "selector_total_visible": total_visible,
        "free_models": total_free,
        "providers": providers,
    }
    if discovery_results:
        data["discovered_not_declared"] = [
            {
                "provider": d["provider"],
                "section": d.get("section"),
                "candidates": [{
                    "id": c["id"],
                    "free_reason": c["reason"],
                    "context": c.get("context_length"),
                    "probe": c.get("probe"),
                    "temporary": probe_temporary_reason(c.get("probe")),
                } for c in d["candidates"]],
            }
            for d in discovery_results
        ]
    path = Path(path).expanduser()
    if path.parent and not path.parent.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
    suffix = path.suffix.lower()
    if suffix in (".yaml", ".yml"):
        try:
            import yaml  # type: ignore
        except ImportError:
            path = path.with_suffix(".json")
        else:
            path.write_text(yaml.safe_dump(data, sort_keys=False, allow_unicode=True,
                                           width=200) + "")
            os.chmod(path, 0o644)
            return path
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    os.chmod(path, 0o644)
    return path


def run_digest(cfg: Dict[str, Any], max_age_days: float) -> int:
    """Digest sin red ni probes nuevos (lo consume check-session.sh en cada arranque)."""
    latest = latest_probe_records()
    pending: List[str] = []
    stale = 0
    for (prov, mid), rec in sorted(latest.items()):
        if rec.get("status") != "tool_ok":
            continue
        age = probe_age_days(rec)
        if age is not None and age > max_age_days:
            stale += 1
            continue
        if prov in GATEWAY_PROVIDERS:
            _, pcfg = provider_section(cfg, prov)
            declared = bool(pcfg) and mid in ((pcfg.get("models") or {}).keys())
            if not declared:
                pending.append(f"{prov}/{mid}")
    estimated: List[str] = []
    for sec in ("provider", "providers"):
        for prov, pcfg in (cfg.get(sec) or {}).items():
            if not isinstance(pcfg, dict):
                continue
            for mid, entry in (pcfg.get("models") or {}).items():
                if isinstance(entry, dict) and "contexto estimado" in str(entry.get("name") or ""):
                    estimated.append(f"{prov}/{mid}")
    # Modelos gratuitos visibles con probe rate_limit/cooldown/timeout de >=1 día
    retry_ready: List[str] = []
    for (prov, mid), rec in sorted(latest.items()):
        status = rec.get("status")
        if status in ("rate_limit", "cooldown", "timeout"):
            age = probe_age_days(rec)
            if age is not None and age >= 1.0:
                retry_ready.append(f"{prov}/{mid}")
    if pending:
        print(f"MODEL_PROBES_PENDING_APPLY: {len(pending)} gratuitos verificados sin declarar: "
              + ", ".join(sorted(pending)))
    if estimated:
        print(f"MODEL_PROBES_ESTIMATED_CTX: {len(estimated)} con contexto estimado (revisar): "
              + ", ".join(sorted(estimated)))
    if stale:
        print(f"MODEL_PROBES_STALE: {stale} veredictos tool_ok de hace >{max_age_days:g} dias — reprobar")
    if retry_ready:
        print(f"MODEL_PROBES_RETRY_READY: {len(retry_ready)} en rate_limit/cooldown/timeout (>=1d): "
              + ", ".join(sorted(retry_ready)) + " — reprobar con --check --probe-missing --inventory-out")
    if not pending and not estimated and not stale and not retry_ready:
        print("MODEL_PROBES_OK: sin pendientes")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--check", action="store_true", help="solo informe (defecto)")
    g.add_argument("--apply", action="store_true", help="backup + escribir config + verificar")
    ap.add_argument("--probe-only", action="append", default=[], metavar="PROVIDER",
                    help="e2e con tool call solo para este proveedor (repetible, lento)")
    ap.add_argument("--probe-paid", action="store_true",
                    help="e2e tambien a los candidatos de pago de los proveedores probados; "
                         "solo se oculta lo que falla el probe")
    ap.add_argument("--discover", action="append", default=[], metavar="GATEWAY",
                    choices=sorted(GATEWAY_PROVIDERS),
                    help="descubrir gratuitos no declarados en el catalogo del gateway "
                         "(freellmapi|omniroute, repetible)")
    ap.add_argument("--probe-discovered", action="store_true",
                    help="probe e2e directo (tool call) a cada candidato descubierto, "
                         "secuencial con pausa; sin esto solo se listan")
    ap.add_argument("--pause", type=float, default=1.0, metavar="SEG",
                    help="pausa entre probes de descubrimiento (defecto 1.0)")
    ap.add_argument("--probe-timeout", type=int, default=45, metavar="SEG",
                    help="timeout por peticion del probe al gateway (defecto 45)")
    ap.add_argument("--json", action="store_true", help="emitir JSON al final")
    ap.add_argument("--inventory-out", nargs="?", metavar="RUTA",
                    const=INVENTORY_DEFAULT,
                    default=None,
                    help="escribe inventario persistido de modelos gratuitos visibles "
                         "(YAML/JSON por extension; sin RUTA: "
                         ".agents/config/model-inventory.yaml del repo actual)")
    ap.add_argument("--digest", action="store_true",
                    help="digest sin red ni probes: pendientes/estimados/caducados del registro "
                         "(lo consume check-session.sh)")
    ap.add_argument("--probe-max-age", type=float, default=7.0, metavar="DIAS",
                    help="antiguedad maxima (dias) de un veredicto para aplicar desde registro "
                         "(defecto 7)")
    ap.add_argument("--probe-missing", action="store_true",
                    help="junto a --check: re-probar TODOS los gratuitos visibles con probe "
                         "ausente/None o caducado (probe_age_days >= --probe-max-age) en todos "
                         "los proveedores del selector, secuencial con --pause; reintenta 1 vez "
                         "si el fallo es transitorio y, si sigue, registra temporary y no oculta; "
                         "nunca modifica opencode.jsonc sin --apply")
    ap.add_argument("--fix-contexts", action="store_true",
                    help="proponer correccion de contextos estimados desde catalogos; "
                         "aplica solo lo aprobado por modelo (TTY o --approve-contexts)")
    ap.add_argument("--approve-contexts", default="", metavar="LISTA",
                    help="aprobaciones por modelo para --fix-contexts: prov/modelo,prov/modelo")
    args = ap.parse_args()
    apply_mode = args.apply
    probe_providers = set(args.probe_only)

    cfg = read_jsonc(CONFIG_PATH)
    if args.digest:
        if args.inventory_out:
            ap.error("--digest no escribe inventario; usa --check --inventory-out")
        return run_digest(cfg, args.probe_max_age)
    disabled_now = list(cfg.get("disabled_providers", []) or [])
    selector = selector_providers()
    auth = auth_providers()
    db_creds = db_credential_providers()
    or_cat = openrouter_catalog() if "openrouter" in selector else {}
    dev_cat = models_dev_catalog()
    # Fallback de contexto para gateways ausentes en models.dev (freellmapi/omniroute).
    gw_ctx: Dict[str, Dict[str, Optional[int]]] = {}
    for gp in sorted(GATEWAY_PROVIDERS & set(selector)):
        _, gpcfg = provider_section(cfg, gp)
        if gpcfg is not None:
            gw_ctx[gp] = {
                (it.get("id") or it.get("name")): catalog_context(it)
                for it in gateway_catalog(gpcfg)
                if (it.get("id") or it.get("name"))
            }
    latest_logs = latest_probe_records()

    if args.fix_contexts:
        if args.inventory_out:
            ap.error("--fix-contexts no escribe inventario; ejecuta --check --inventory-out")
        approve = {s.strip() for s in args.approve_contexts.split(",") if s.strip()}
        return run_fix_contexts(cfg, dev_cat, or_cat, gw_ctx, approve)

    if probe_providers or args.probe_missing or (args.discover and args.probe_discovered):
        SENTINEL_PATH.write_text(SENTINEL_TOKEN + "\n")

    results: List[Dict[str, Any]] = []
    add_disabled: List[str] = []
    unverified: List[str] = []
    hide_entries: Dict[str, List[str]] = {}

    for provider in sorted(selector, key=lambda p: -len(selector[p])):
        models = selector[provider]
        creds = credential_sources(provider, cfg, auth, db_creds)
        free = []
        for mid in models:
            reason = free_reason(provider, mid, or_cat)
            if reason:
                info = or_cat.get(mid, {}) if provider == "openrouter" else {}
                dv = dev_cat.get(provider, {}).get(mid, {})
                gwc = gw_ctx.get(provider, {}).get(mid)
                if dv.get("context"):
                    ctx, ctx_src = dv.get("context"), "models.dev"
                elif info.get("context_length"):
                    ctx, ctx_src = info.get("context_length"), "openrouter"
                elif gwc:
                    ctx, ctx_src = gwc, "gateway"
                else:
                    ctx, ctx_src = None, None
                tools_v = dv.get("tools") if dv.get("tools") is not None else info.get("tools")
                free.append({
                    "id": mid, "reason": reason,
                    "context_length": ctx,
                    "ctx_source": ctx_src,
                    "output_length": dv.get("output") or info.get("output_length"),
                    "tools": tools_v,
                    "ctx_declared": declared_context(cfg, provider, mid),
                })
        already_hidden = existing_disabled_models(cfg, provider)

        paid_ids = [m for m in models if m not in {f["id"] for f in free}]

        probes: Dict[str, Dict[str, Any]] = {}
        if provider in probe_providers and free:
            for idx, f in enumerate(free):
                if idx:
                    time.sleep(max(0.0, args.pause))
                res = probe_e2e(provider, f["id"])
                if is_transient_probe(res):
                    # Un reintento tras pausa ante fallo transitorio (timeout/5xx).
                    time.sleep(max(0.0, args.pause))
                    res2 = probe_e2e(provider, f["id"])
                    res2["attempts"] = 2
                    res2["retry_of"] = f"{res.get('status')}: {res.get('error')}"
                    res = res2
                probes[f["id"]] = res
                append_probe_log({
                    "date": res.get("date"), "provider": provider, "model": f["id"],
                    "status": res.get("status"), "error": res.get("error"),
                    "tool": res.get("tool"), "reason": f["reason"],
                    "context_length": f.get("context_length"),
                    "rate_limit": res.get("rate_limit"),
                    "served_model": res.get("served_model"),
                    "via": "opencode-run",
                })

        paid_probes: Dict[str, Dict[str, Any]] = {}
        if provider in probe_providers and args.probe_paid:
            for mid in paid_ids:
                paid_probes[mid] = probe_e2e(provider, mid)

        # --- --probe-missing: re-probar gratuitos con probe ausente o caducado ---
        # Candidatos: probe ausente/None o probe_age_days(probe) >= probe_max_age
        # (edad desconocida tambien cuenta como ausente). Un probe vigente
        # (< probe_max_age) NO se re-prueba, sea cual sea su estado.
        if args.probe_missing and free:
            probed = 0
            for f in free:
                rec = latest_logs.get((provider, f["id"]))
                if rec is not None:
                    age = probe_age_days(rec)
                    if age is not None and age < args.probe_max_age:
                        continue
                if probed:
                    time.sleep(max(0.0, args.pause))
                probed += 1
                res = probe_e2e(provider, f["id"])
                if is_transient_probe(res):
                    # Un reintento tras pausa ante fallo transitorio (como --probe-only).
                    time.sleep(max(0.0, args.pause))
                    res2 = probe_e2e(provider, f["id"])
                    res2["attempts"] = 2
                    res2["retry_of"] = f"{res.get('status')}: {res.get('error')}"
                    res = res2
                # Registrar siempre el veredicto; si sigue transitorio (429/
                # timeout/cooldown/5xx) el inventario lo marca temporary.
                record = {
                    "date": res.get("date"), "provider": provider, "model": f["id"],
                    "status": res.get("status"), "error": res.get("error"),
                    "tool": res.get("tool"), "reason": f["reason"],
                    "context_length": f.get("context_length"),
                    "rate_limit": res.get("rate_limit"),
                    "served_model": res.get("served_model"),
                    "via": "opencode-run",
                }
                if res.get("attempts") is not None:
                    record["attempts"] = res["attempts"]
                if res.get("retry_of") is not None:
                    record["retry_of"] = res["retry_of"]
                append_probe_log(record)
                # Actualizar latest_logs para que write_inventory lo refleje inmediatamente
                latest_logs[(provider, f["id"])] = res
                # NO se oculta el modelo aunque falle (regla: temporal no es evidencia)

        cls = classify_provider(provider, disabled_now, probes, creds, free)

        visible_paid = paid_ids
        # Regla: ocultar un modelo exige evidencia e2e de ese modelo (probe fallido);
        # en openrouter, precio > 0 en catalogo tambien cuenta como evidencia.
        to_hide = []
        for mid in visible_paid:
            if mid in already_hidden:
                continue
            pp = paid_probes.get(mid)
            if pp is not None:
                # Un fallo temporal (429/cooldown/timeout) no prueba que el
                # modelo sea inusable: no se oculta por eso.
                if pp["status"] != "tool_ok" and probe_temporary_reason(pp) is None:
                    to_hide.append(mid)
            elif provider == "openrouter" and or_cat.get(mid, {}).get("precio0") is False:
                to_hide.append(mid)
        if cls in ("usable", "usable_sin_probe", "mal_configurado") and to_hide:
            hide_entries[provider] = to_hide
        # Deshabilitar exige evidencia e2e de fallo duro en este run; un
        # rate-limit/cooldown/timeout deja al proveedor en "sin evidencia".
        has_evidence = probes_all_hard_fail(probes) or (
            not probes and probes_all_hard_fail(paid_probes))
        if cls in ("sin_credenciales", "solo_pago", "error_proveedor") and provider not in disabled_now:
            if has_evidence:
                add_disabled.append(provider)
            else:
                unverified.append(provider)

        results.append({
            "provider": provider,
            "models_visible": len(models),
            "free_candidates": free,
            "credentials": creds,
            "classification": cls,
            "evidence": has_evidence,
            "probe": probes or None,
            "probe_paid": paid_probes or None,
            "already_hidden_paid": len(already_hidden),
            "to_hide_paid": to_hide,
        })

    # --- Descubrimiento en gateways: candidatos gratuitos no declarados ---
    discovery_results: List[Dict[str, Any]] = []
    add_models: Dict[str, Dict[str, Any]] = {}
    add_estimated: Dict[str, List[str]] = {}
    discovery_sections: Dict[str, str] = {}
    for gprov in args.discover:
        sec, pcfg, cands = discover_candidates(gprov, cfg)
        entry_rec: Dict[str, Any] = {
            "provider": gprov, "section": sec,
            "candidates": cands, "note": None, "additions": [],
        }
        if pcfg is None:
            entry_rec["note"] = "proveedor no declarado en el jsonc"
            discovery_results.append(entry_rec)
            continue
        discovery_sections[gprov] = sec  # type: ignore[assignment]
        if not cands:
            entry_rec["note"] = "sin candidatos gratuitos no declarados en catalogo"
        disabled_g = gprov in disabled_now
        if disabled_g:
            entry_rec["note"] = "proveedor en disabled_providers: se lista sin probar ni declarar"
        opts = pcfg.get("options", {}) or {}
        base_url = opts.get("baseURL") or ""
        api_key = opts.get("apiKey")
        declared_models = pcfg.get("models") or {}
        sample = next((v for v in declared_models.values() if isinstance(v, dict)), {})
        sample_limit = sample.get("limit") or {}
        default_ctx = sample_limit.get("context") or 128000
        default_out = sample_limit.get("output") or 8192
        prefix = pcfg.get("name") or gprov
        if args.probe_discovered and not disabled_g:
            for idx, cand in enumerate(cands):
                if idx:
                    time.sleep(max(0.0, args.pause))
                res = probe_gateway(base_url, api_key, cand["id"], args.probe_timeout)
                cand["probe"] = res
                append_probe_log({
                    "date": res.get("date"), "provider": gprov, "model": cand["id"],
                    "status": res.get("status"), "error": res.get("error"),
                    "tool": res.get("tool"), "reason": cand["reason"],
                    "context_length": cand.get("context_length"),
                    "rate_limit": res.get("rate_limit"),
                    "served_model": res.get("served_model"),
                })
                if res.get("status") == "tool_ok":
                    # Nombre limpio sin prefijo; OpenCode ya agrupa por proveedor
                    model_short = cand["id"].split("/")[-1] if "/" in cand["id"] else cand["id"]
                    add_models.setdefault(gprov, {})[cand["id"]] = {
                        "name": f"{prefix} {model_short}"
                                + (" (contexto estimado)" if not cand.get("context_length") else ""),
                        "tool_call": True,
                        "cost": {"input": 0, "output": 0},
                        "limit": {
                            "context": cand.get("context_length") or default_ctx,
                            "output": default_out,
                        },
                    }
                    entry_rec["additions"].append(cand["id"])
                    if not cand.get("context_length"):
                        add_estimated.setdefault(gprov, []).append(cand["id"])
        elif not disabled_g:
            # Sin probe en este run: altas desde el registro de probes (tool_ok con fecha).
            # El contexto s/d se declara con el valor de muestra y queda marcado como
            # estimado (puede compactar pronto si el modelo real admite mas).
            for cand in eligible_from_log(cands, latest_logs, gprov, args.probe_max_age):
                rec = latest_logs.get((gprov, cand["id"])) or {}
                cand["probe"] = {"status": "tool_ok", "date": rec.get("date"),
                                 "error": None, "rate_limit": rec.get("rate_limit"),
                                 "from_log": True}
                # Nombre limpio sin prefijo; OpenCode ya agrupa por proveedor
                model_short = cand["id"].split("/")[-1] if "/" in cand["id"] else cand["id"]
                add_models.setdefault(gprov, {})[cand["id"]] = {
                    "name": f"{prefix} {model_short}"
                            + (" (contexto estimado)" if not cand.get("context_length") else ""),
                    "tool_call": True,
                    "cost": {"input": 0, "output": 0},
                    "limit": {
                        "context": cand.get("context_length") or default_ctx,
                        "output": default_out,
                    },
                }
                entry_rec["additions"].append(cand["id"])
                if not cand.get("context_length"):
                    add_estimated.setdefault(gprov, []).append(cand["id"])
        discovery_results.append(entry_rec)

    total_visible = sum(r["models_visible"] for r in results)

    print("=== LIMPIEZA SELECTOR OPENCODE ===")
    print(f"Modo: {'APPLY' if apply_mode else 'CHECK'} | proveedores visibles: {len(results)} | modelos: {total_visible}")
    print()
    print(f"{'PROVEEDOR':<26} {'VISIBLES':>8} {'FREE':>5} {'CLASIFICACION':<18} DETALLE")
    print("-" * 110)
    for r in results:
        det = ""
        if r["classification"] == "sin_credenciales":
            det = "sin clave en jsonc/env/auth.json"
        elif r["classification"] == "solo_pago":
            det = "sin candidatos gratuitos"
        elif r["classification"] in ("error_proveedor", "mal_configurado") and r["probe"]:
            first_err = next((p["error"] for p in r["probe"].values() if p["error"]), "")
            det = (first_err or "")[:70]
        elif r["already_hidden_paid"]:
            det = f"ya ocultos de pago: {r['already_hidden_paid']}"
        print(f"{r['provider']:<26} {r['models_visible']:>8} {len(r['free_candidates']):>5} "
              f"{r['classification']:<18} {det}")
        for f in r["free_candidates"]:
            extra = ""
            if f["context_length"] is not None:
                extra = f" ctx={f['context_length']} tools={f['tools']}"
            pstat = f" probe={r['probe'][f['id']]['status']}" if r["probe"] and f["id"] in r["probe"] else ""
            print(f"    free: {f['id']} [{f['reason']}]{extra}{pstat}")
        for pid, pres in (r.get("probe_paid") or {}).items():
            print(f"    paid: {pid} probe={pres['status']}")

    # --- Limites por modelo gratuito verificado (sin aplicar cambios) ---
    lim_rows = [(r["provider"], f) for r in results for f in r["free_candidates"]]
    if lim_rows:
        print()
        print("LIMITES POR MODELO GRATUITO VERIFICADO "
              "(ctx/salida: models.dev > openrouter > gateway; rl = rate-limit observado):")
        print(f"  {'MODELO':<62} {'CTX':>9} {'SALIDA':>8} {'TOOLS':>6} {'DECLARADO':>10}  RATE-LIMIT  FECHA-PROBE")
        for prov, f in lim_rows:
            r = next(x for x in results if x["provider"] == prov)
            cur = (r.get("probe") or {}).get(f["id"]) or {}
            log = latest_logs.get((prov, f["id"]), {})
            rl = cur.get("rate_limit") or log.get("rate_limit")
            pdate = cur.get("date") or log.get("date") or "-"
            disp = ""
            if (f.get("ctx_declared") and f.get("context_length")
                    and f["ctx_declared"] != f["context_length"]):
                disp = (f"  ⚠ declarado {f['ctx_declared']} != catalogo "
                        f"{f['context_length']} ({f.get('ctx_source')})")
            print(f"  {prov + '/' + f['id']:<62} {str(f.get('context_length')):>9} "
                  f"{str(f.get('output_length')):>8} {str(f.get('tools')):>6} "
                  f"{str(f.get('ctx_declared') or '-'):>10}  "
                  f"{rate_summary(rl):<40} {pdate}{disp}")

    if discovery_results:
        print()
        print("DESCUBRIMIENTO GATEWAYS (candidatos gratuitos no declarados):")
        for d in discovery_results:
            print(f"  {d['provider']} [{d.get('section') or '-'}]: "
                  f"{len(d['candidates'])} candidatos"
                  + (f" — {d['note']}" if d.get("note") else ""))
            for cand in d["candidates"]:
                p = cand.get("probe")
                if p:
                    ptxt = f"probe={p['status']} {p.get('date') or ''}"
                    if p.get("status") != "tool_ok" and p.get("error"):
                        ptxt += f" | {p['error'][:140]}"
                elif args.probe_discovered:
                    ptxt = "probe=pendiente"
                else:
                    ptxt = "sin probe (usar --probe-discovered)"
                print(f"    cand: {cand['id']} [{cand['reason']}] "
                      f"ctx={cand.get('context_length')} {ptxt}")

    print()
    print("PROPUESTA:")
    print(f"  disabled_providers += {add_disabled or 'ninguno'}")
    for prov, ids in (hide_entries or {}).items():
        print(f"  providers.{prov}.models disabled:true += {len(ids)} modelos de pago")
    for prov, entries in (add_models or {}).items():
        sec = discovery_sections.get(prov, "provider")
        print(f"  {sec}.{prov}.models += {len(entries)} modelos gratuitos verificados (probe tool_ok)")
        if add_estimated.get(prov):
            print(f"  ⚠ {prov}: contexto ESTIMADO (valor de muestra, revisar al dar el catalogo el dato): {add_estimated[prov]}")
    already = {r['provider']: r['already_hidden_paid'] for r in results if r['already_hidden_paid']}
    if already:
        print(f"  ya aplicado (disabled por modelo): {already}")
    if unverified:
        print(f"  sin evidencia e2e (no se propone deshabilitar): {unverified}"
              " — verificar con --probe-only")
    if not add_disabled and not hide_entries and not add_models and not unverified:
        print("  sin cambios: el estado actual ya cumple la limpieza")

    if args.json:
        print("\nJSON:")
        print(json.dumps({
            "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S"),
            "mode": "apply" if apply_mode else "check",
            "results": results,
            "discovery": discovery_results,
            "proposal": {"add_disabled_providers": add_disabled, "hide_paid": hide_entries,
                         "add_models": {p: sorted(e) for p, e in add_models.items()},
                         "unverified": unverified},
        }, indent=2, ensure_ascii=False))

    if args.inventory_out:
        inv_path = (default_inventory_path()
                    if args.inventory_out is INVENTORY_DEFAULT
                    else Path(args.inventory_out))
        inv_path = write_inventory(inv_path, results, selector,
                                   cfg, latest_logs, or_cat, dev_cat, gw_ctx,
                                   discovery_results)
        print(f"\n[INVENTARIO] {inv_path} — "
              f"{sum(len(r['free_candidates']) for r in results)} gratuitos visibles")

    if not apply_mode:
        print("\n[CHECK] No se ha tocado la config.")
        return 0

    if not add_disabled and not hide_entries and not add_models:
        print("\n[APPLY] Nada que aplicar; config intacta.")
        return 0

    ts = time.strftime("%Y%m%d-%H%M%S")
    backup = CONFIG_PATH.with_name(f"opencode.jsonc.backup-{ts}")
    shutil.copy2(CONFIG_PATH, backup)
    os.chmod(backup, 0o600)

    cfg["disabled_providers"] = sorted(set(disabled_now) | set(add_disabled))
    providers_cfg = cfg.setdefault("providers", {})
    for prov, ids in hide_entries.items():
        models_cfg = providers_cfg.setdefault(prov, {}).setdefault("models", {})
        for mid in ids:
            entry = models_cfg.setdefault(mid, {})
            if isinstance(entry, dict):
                entry["disabled"] = True
    # Altas de descubrimiento: bajo la seccion existente del gateway, sin pisar declarados.
    for prov, entries in add_models.items():
        sec = discovery_sections.get(prov, "provider")
        models_cfg = cfg.setdefault(sec, {}).setdefault(prov, {}).setdefault("models", {})
        for mid, entry in entries.items():
            if mid not in models_cfg:
                models_cfg[mid] = entry
    CONFIG_PATH.write_text(json.dumps(cfg, indent=2, ensure_ascii=False) + "\n")
    os.chmod(CONFIG_PATH, 0o600)

    # El servicio recarga el fichero con retardo: sondear hasta que el conteo estabilice.
    time.sleep(3)
    after = selector_providers()
    total_after = sum(len(v) for v in after.values())
    for _ in range(5):
        time.sleep(3)
        again = selector_providers()
        again_total = sum(len(v) for v in again.values())
        if again_total == total_after:
            break
        after, total_after = again, again_total
    print(f"\n[APPLY] backup={backup} aplicado y verificado:")
    print(f"  modelos visibles: {total_visible} -> {total_after}")
    for prov in sorted(after, key=lambda p: -len(after[p])):
        print(f"  {prov}: {len(after[prov])}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
