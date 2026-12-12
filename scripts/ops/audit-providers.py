#!/usr/bin/env python3
"""Audita proveedores conectados a OpenCode (los que muestra el selector).

1. Lista literal: proveedores de `opencode models` + conteo modelos
2. Probe mínimo a modelo gratuito candidato por proveedor
3. Clasifica: usable, sin credenciales / mal configurado, solo de pago, error
4. Propuesta: whitelist + disabled_providers
"""

import json
import sys
import os
import subprocess
import time
from pathlib import Path
from typing import Dict, List, Any, Optional, Tuple
import urllib.request
import urllib.error


CONFIG_PATH = Path.home() / ".config" / "opencode" / "opencode.jsonc"


def read_config() -> Dict[str, Any]:
    """Lee el config JSONC (maneja comentarios)."""
    content = CONFIG_PATH.read_text()
    try:
        return json.loads(content)
    except json.JSONDecodeError:
        lines = []
        in_block = False
        for line in content.split("\n"):
            if in_block:
                if "*/" in line:
                    line = line[line.index("*/") + 2:]
                    in_block = False
                else:
                    continue
            if "/*" in line:
                if "*/" in line:
                    line = line[:line.index("/*")] + line[line.index("*/") + 2:]
                else:
                    line = line[:line.index("/*")]
                    in_block = True
            if "//" in line:
                line = line[:line.index("//")]
            lines.append(line)
        return json.loads("\n".join(lines))


def get_selector_providers() -> Dict[str, List[str]]:
    """Ejecuta `opencode models` y retorna {provider: [model_names_without_prefix]}.

    Formato de salida: provider/model-name  o  provider/sub1/sub2/name
    El provider es el primer segmento antes de '/'.
    El nombre del modelo es todo lo que sigue al primer '/'.
    """
    try:
        result = subprocess.run(
            ["opencode", "models"], capture_output=True, text=True, timeout=30
        )
        lines = result.stdout.strip().split("\n")
    except Exception as e:
        print(f"ERROR ejecutando opencode models: {e}", file=sys.stderr)
        return {}

    providers: Dict[str, List[str]] = {}
    for line in lines:
        line = line.strip()
        if not line or "/" not in line:
            continue
        # Provider es el primer segmento
        slash_idx = line.index("/")
        provider = line[:slash_idx]
        # Modelo es todo después del primer '/'
        model_name = line[slash_idx + 1 :]
        # Algunos modelos tienen rutas anidadas; normalizamos a nombre base
        # Quitamos sub-paths adicionales después de la última /
        # Ej: 'qwen/qwen3-coder-next' -> modelo 'qwen3-coder-next'
        # Pero guardamos el nombre completo para comparar con KNOWN_FREE
        if provider not in providers:
            providers[provider] = []
        providers[provider].append(model_name)

    return providers


# Conocidos gratuitos por proveedor (verificados por nombre de modelo)
KNOWN_FREE: Dict[str, set] = {
    "freellmapi": {
        "auto",
        "auto:solo-gratuitos",
        "fusion",
        "free-router",
        "gemini-3.8-flash",
        "gemini-3.7-flash",
        "gemini-3.6-flash",
        "gemini-3.5-flash",
        "gemini-3.5-flash-lite",
        "gemini-flash",
        "gemini-flash-lite",
        "gemini-3.1-flash-lite",
        "gemini-3.1-flash-lite-preview",
        "deepseek-v4-flash",
        "deepseek-v4-flash-0731",
        "deepseek-v4-pro",
        "deepseek-v4.1-flash",
        "deepseek-v3.1",
        "deepseek-v3.2",
        "glm-4.7-flash",
        "glm-5.3-flash",
        "glm-5.3",
        "glm-4.5-flash",
        "nemotron-3-ultra",
        "nemotron-3-ultra-550b",
        "nemotron-3.5-lightning",
        "nemotron-3.5-super-vl",
        "nemotron-3-nano-omni-30b-a3b-reasoning",
        "qwen3.8-flash",
        "qwen3.7-flash",
        "qwen3.6-flash",
        "qwen3.5-flash",
        "qwen3-coder",
        "qwen3-max",
        "qwen3-next-80b-a3b-instruct",
        "minimax-m3",
        "minimax-m3.1-flash",
        "kimi-k3",
        "llama-3.1-8b",
        "llama-3.1-70b",
        "gemma-4-26b-a4b",
        "gemma-4-31b",
        "phi-4",
        "codestral",
        "codestral-latest",
        "command-r",
        "command-r7b",
        "command-a",
    },
    "omniroute": {
        "gratuito",
        "calidad",
        "blog",
        "codigo",
        "auto/coding:free",
        "auto/cheap",
        "auto/best-free",
        "auto/free",
        "auto:free",
        "freellmapi/deepseek-v4-pro",
        "freellmapi/nemotron-3-ultra-550b",
        "freellmapi/gemini-3.5-flash-lite",
        "huggingchat/google/gemma-4-31b-it",
        "huggingchat/google/gemma-4-31B-it",
        "openrouter/qwen/qwen3-coder-next",
    },
    "openrouter": set(),  # no free defaults without explicit :free
    "cloudflare-ai-gateway": set(),
    "cloudflare-workers-ai": set(),
    "opencode": set(),
    "groq": set(),
}


def get_free_candidates(provider: str, models: List[str]) -> List[str]:
    """Retorna modelos gratuitos detectados en la lista del selector.

    Los model_names del selector como 'deepseek-v4-pro' se comparan
    contra KNOWN_FREE[provider] que contiene nombres sin prefijo.
    """
    free_set = KNOWN_FREE.get(provider, set())
    candidates = []
    for m in models:
        if m in free_set:
            candidates.append(m)
    return candidates


# Base URLs y API keys por proveedor (para probe)
PROVIDER_ENDPOINTS = {
    "freellmapi": {
        "base_url": os.environ.get("FREELLMAPI_BASE_URL", "http://192.0.2.10:3001/v1"),
        "api_key_env": "FREELLMAPI_API_KEY",
    },
    "omniroute": {
        "base_url": os.environ.get("OMNIROUTE_BASE_URL", "http://192.0.2.10:20128/v1"),
        "api_key_env": "OMNIROUTE_API_KEY",
    },
    "openrouter": {
        "base_url": "https://openrouter.ai/api/v1",
        "api_key_env": "OPENROUTER_API_KEY",
    },
    "groq": {
        "base_url": "https://api.groq.com/openai/v1",
        "api_key_env": "GROQ_API_KEY",
    },
    "cloudflare-ai-gateway": {
        "base_url": "https://gateway.ai.cloudflare.com/v1",
        "api_key_env": "CLOUDFLARE_API_TOKEN",
    },
    "cloudflare-workers-ai": {
        "base_url": "https://api.cloudflare.com/client/v4/accounts",
        "api_key_env": "CLOUDFLARE_API_TOKEN",
    },
    "opencode": {
        "base_url": None,
        "api_key_env": None,
    },
}


def get_provider_config(provider: str) -> Tuple[Optional[str], Optional[str]]:
    """Obtiene base_url y api_key para un proveedor.

    Primero intenta jsonc, luego PROVIDER_ENDPOINTS + env.
    """
    # Primero intenta jsonc
    config = read_config()
    if provider in config.get("provider", {}):
        pconfig = config["provider"][provider]
        base_url = pconfig.get("options", {}).get("baseURL")
        api_key = pconfig.get("options", {}).get("apiKey")
        if base_url and api_key:
            return base_url, api_key

    # Luego intenta PROVIDER_ENDPOINTS + env
    endpoint_info = PROVIDER_ENDPOINTS.get(provider)
    if endpoint_info:
        base_url = endpoint_info["base_url"]
        api_key_env = endpoint_info["api_key_env"]
        api_key = os.environ.get(api_key_env) if api_key_env else None
        return base_url, api_key

    return None, None


def probe_model(base_url: str, api_key: str, model_name: str, timeout: int = 30) -> Dict[str, Any]:
    """Probe: /models + chat completion simple."""
    result = {
        "model_tested": model_name,
        "status": "unknown",
        "error": None,
        "latency_ms": None,
        "chat_latency_ms": None,
    }

    # 1. /models
    try:
        url = base_url.rstrip("/") + "/models"
        req = urllib.request.Request(url)
        req.add_header("Authorization", f"Bearer {api_key}")
        req.add_header("Content-Type", "application/json")
        start = time.time()
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.load(resp)
        result["latency_ms"] = int((time.time() - start) * 1000)
    except urllib.error.HTTPError as e:
        result["status"] = "error"
        result["error"] = f"HTTP {e.code}: {e.reason}"
        return result
    except Exception as e:
        result["status"] = "error"
        result["error"] = str(e)
        return result

    # 2. chat completion
    try:
        url = base_url.rstrip("/") + "/chat/completions"
        payload = {
            "model": model_name,
            "messages": [{"role": "user", "content": "OK"}],
            "max_tokens": 5,
            "temperature": 0,
        }
        req = urllib.request.Request(url, data=json.dumps(payload).encode())
        req.add_header("Authorization", f"Bearer {api_key}")
        req.add_header("Content-Type", "application/json")
        start = time.time()
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.load(resp)
        result["chat_latency_ms"] = int((time.time() - start) * 1000)

        choices = data.get("choices", [])
        if choices and choices[0].get("message", {}).get("content"):
            result["status"] = "usable"
        else:
            result["status"] = "error"
            result["error"] = "Respuesta vacía"
    except urllib.error.HTTPError as e:
        err_body = e.read().decode() if e.fp else ""
        result["status"] = "error"
        if e.code in (401, 403) or "auth" in err_body.lower() or "account" in err_body.lower():
            result["error"] = f"Auth error ({e.code}): {err_body[:200]}"
        elif e.code == 402 or "payment" in err_body.lower() or "quota" in err_body.lower() or "billing" in err_body.lower():
            result["error"] = f"Payment required ({e.code}): {err_body[:200]}"
        elif e.code == 404:
            result["error"] = f"Model not found ({e.code}): {err_body[:200]}"
        else:
            result["error"] = f"HTTP {e.code}: {err_body[:200]}"
    except Exception as e:
        result["status"] = "error"
        result["error"] = str(e)

    return result


def classify_provider(probe_result: Dict[str, Any], has_free: bool) -> str:
    """Clasifica: usable, sin_credenciales, solo_pago, error_proveedor."""
    if not has_free:
        return "solo_pago"
    if probe_result is None:
        return "sin_credenciales"
    if probe_result["status"] == "usable":
        return "usable"
    err = probe_result.get("error", "").lower()
    if any(k in err for k in ["auth", "401", "403", "account", "unauthorized"]):
        return "sin_credenciales"
    if any(k in err for k in ["payment", "402", "quota", "billing", "credit"]):
        return "solo_pago"
    return "error_proveedor"


def main():
    print("=== AUDITORÍA PROVEEDORES OPENCODE (selector) ===\n")

    # 1. Obtener proveedores del selector
    selector = get_selector_providers()
    if not selector:
        print("No se pudieron obtener proveedores del selector.", file=sys.stderr)
        sys.exit(1)

    # Ordenar por cantidad de modelos (descendente)
    providers_sorted = sorted(selector.keys(), key=lambda p: -len(selector[p]))

    print(f"Proveedores en selector: {len(providers_sorted)}\n")

    audit = []

    for provider in providers_sorted:
        models = selector[provider]
        model_count = len(models)
        free_candidates = get_free_candidates(provider, models)

        print(f"--- {provider} ---")
        print(f"  Modelos en selector: {model_count}")
        print(f"  Candidatos gratuitos: {len(free_candidates)}")
        if free_candidates:
            print(f"  Primer candidato: {free_candidates[0]}")

        # Obtener credenciales
        base_url, api_key = get_provider_config(provider)

        if not base_url or not api_key:
            classification = "sin_credenciales"
            probe = None
            print(f"  Credenciales: NO (sin baseURL/apiKey)")
        elif not free_candidates:
            classification = "solo_pago"
            probe = None
            print(f"  Candidatos gratuitos: NINGUNO → solo_pago")
        else:
            # Probe con primer candidato gratuito
            model_to_test = free_candidates[0]
            print(f"  Probando: {model_to_test}...")
            probe = probe_model(base_url, api_key, model_to_test)
            classification = classify_provider(probe, has_free=True)
            print(f"  Resultado: {probe['status']}")
            if probe["error"]:
                print(f"  Error: {probe['error']}")
            if probe.get("latency_ms"):
                print(f"  /models: {probe['latency_ms']}ms")
            if probe.get("chat_latency_ms"):
                print(f"  chat: {probe['chat_latency_ms']}ms")

        audit.append(
            {
                "provider": provider,
                "models_total": model_count,
                "free_candidates": free_candidates,
                "classification": classification,
                "probe": probe,
            }
        )
        print()

    # Tabla resumen
    print("=" * 90)
    print(
        f"{'PROVEEDOR':<28} {'MODELOS':>8} {'FREE':>5} {'CLASIFICACIÓN':<18} {'DETALLE'}"
    )
    print("-" * 90)

    to_keep = []
    to_disable = []

    for a in audit:
        p = a["provider"]
        models = a["models_total"]
        free = len(a["free_candidates"])
        cls = a["classification"]
        err = ""
        if a["probe"] and a["probe"].get("error"):
            err = a["probe"]["error"][:60]
        elif cls == "sin_credenciales":
            err = "sin baseURL/apiKey"
        elif cls == "solo_pago":
            err = "sin candidatos gratuitos"

        print(f"{p:<28} {models:>8} {free:>5} {cls:<18} {err}")

        if cls == "usable":
            to_keep.append(p)
        else:
            to_disable.append(p)

    print("-" * 90)
    print()
    print("PROPUESTA:")
    print(f"  CONSERVAR (usable + whitelist free): {to_keep}")
    print(f"  DISABLED_PROVIDERS: {to_disable}")

    # JSON
    print("\nJSON:")
    print(
        json.dumps(
            {
                "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S"),
                "results": audit,
                "proposal": {"keep": to_keep, "disable": to_disable},
            },
            indent=2,
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()