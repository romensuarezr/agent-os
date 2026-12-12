#!/usr/bin/env python3
"""Probe de tool calling de Ollama local (Sprint 51, T-264/T-267).

Se ejecuta EN el nodo de inferencia, normalmente por SSH y con el script en
stdin para no depender de rutas remotas:

    ssh <nodo> python3 - qwen2.5:3b mistral-nemo:12b

Sin argumentos lista `/api/tags` y prueba todos los modelos. Por cada modelo
emite UNA línea JSON con texto, tool calling, latencias y estado HTTP. Solo
habla con 127.0.0.1:11434: no maneja claves ni secretos.

Regla de aceptación (T-264): tool calling válido es `tool_calls[0]` con
`eco` y `valor == 42`. Texto sin llamada no acredita nada.
"""
import json
import sys
import time
import urllib.error
import urllib.request

BASE = "http://127.0.0.1:11434"
TIMEOUT = 120


def request(method, path, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(
        BASE + path,
        data=data,
        headers={"Content-Type": "application/json"},
        method=method,
    )
    start = time.time()
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
            return resp.status, json.loads(resp.read().decode()), int((time.time() - start) * 1000)
    except urllib.error.HTTPError as exc:
        return exc.code, {}, int((time.time() - start) * 1000)
    except Exception as exc:  # noqa: BLE001 - se reporta como texto acotado
        return None, {"error": str(exc)[:120]}, int((time.time() - start) * 1000)


def list_models():
    code, body, _ = request("GET", "/api/tags")
    if code != 200 or not isinstance(body, dict):
        return [], f"tags http={code}"
    return [m.get("name", "") for m in body.get("models", []) if m.get("name")], None


def probe(model):
    model = model[:-7] if model.endswith(":latest") else model
    text_http, _, text_ms = request(
        "POST",
        "/v1/chat/completions",
        {
            "model": model,
            "max_tokens": 256,
            "messages": [{"role": "user", "content": "Responde solo: pong"}],
        },
    )
    tools_http, body, tools_ms = request(
        "POST",
        "/v1/chat/completions",
        {
            "model": model,
            "max_tokens": 256,
            "tool_choice": "auto",
            "messages": [{"role": "user", "content": "Usa la herramienta eco con el valor 42."}],
            "tools": [
                {
                    "type": "function",
                    "function": {
                        "name": "eco",
                        "description": "Devuelve el valor recibido",
                        "parameters": {
                            "type": "object",
                            "properties": {"valor": {"type": "integer"}},
                            "required": ["valor"],
                        },
                    },
                }
            ],
        },
    )
    status = "no-tool-call"
    try:
        msg = ((body.get("choices") or [{}])[0].get("message") or {})
        calls = msg.get("tool_calls") or []
        fn = (calls[0].get("function") or {}) if calls else {}
        args = fn.get("arguments")
        if isinstance(args, str):
            args = json.loads(args)
        if fn.get("name") == "eco" and (args or {}).get("valor") == 42:
            status = "ok"
        elif calls:
            status = "bad-args"
    except Exception:  # noqa: BLE001 - cuerpo inesperado
        status = "bad-body"
    return {
        "model": model,
        "text_http": text_http,
        "text_ms": text_ms,
        "tools_http": tools_http,
        "tools_status": status,
        "tools_ms": tools_ms,
    }


def main(argv):
    if argv:
        models, warning = list(argv), None
    else:
        models, warning = list_models()
    if warning:
        print(json.dumps({"model": "*", "tools_status": "error", "detail": warning}))
    for model in models:
        print(json.dumps(probe(model), ensure_ascii=False), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
