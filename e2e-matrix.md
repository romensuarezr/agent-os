# Matriz E2E inferencia — 2026-12-11T20:21:46Z

Veredicto: **con-fallos**

## direct

| Objetivo | Modelos | Probe | Tools | Servido | ms | Cuota | Detalle |
|---|---|---|---|---|---|---|---|
| groq | ok (11) | ok | ok | openai/gpt-oss-120b | 730 | cabeceras 997 | - |
| mistral | ok (51) | rate-limit-429 | rate-limit-429 | - | 411 | cabeceras 0 | {"object":"error","message":"Rate limit exceeded","type":"rate_limited","param":null,"code":"1300","raw_status_code":429 |
| openrouter | ok (434) | ok | ok | meta/muse-ember-1.1:free | 2001 | sin señal  | - |
| sambanova | ok (4) | http-402 | http-402 | - | 810 | sin señal  | {"error":{"balance_units":0,"billing_portal_url":"https://cloud.sambanova.ai/plans/billing","code":"PAYMENT_METHOD_REQUI |
| cerebras | ok (3) | not-found-404 | not-found-404 | - | 368 | sin señal  | {"message":"Model does not exist or you do not have access to it.","type":"not_found_error","param":"model","code":"mode |
| google-ai-studio | ok (70) | ok | ok | gemini-flash-latest | 36143 | sin señal  | - |
| zhipu | ok (13) | http-400 | http-400 | - | 498 | sin señal  | {"error":{"code":"1211","message":"Unknown Model, please check the model code."}} |
| huggingface | ok (104) | http-400 | http-400 | - | 467 | sin señal  | {"error":{"message":"The requested model 'Qwen/Qwen2.5-7B-Instruct' is not supported by any provider you have enabled.", |
| ollama-local | ok (5) | ok | ok | qwen2.5:3b | 988 | sin señal  | - |

## freellmapi

| Objetivo | Modelos | Probe | Tools | Servido | ms | Cuota | Detalle |
|---|---|---|---|---|---|---|---|
| freellmapi/auto | ok (220) | ok | ok | gemma-4-26b-a4b-it-luminous:free | 11815 | cabeceras 117 | - |
| freellmapi/search | None | skipped | - | - | - | None  | endpoint de búsqueda sin verificar: define FREELLMAPI_SEARCH_URL para sondearlo |

## freellmapi_search

| Objetivo | Modelos | Probe | Tools | Servido | ms | Cuota | Detalle |
|---|---|---|---|---|---|---|---|
| freellmapi/search | None | None | - | - | 431 | None  | - |

## omniroute

| Objetivo | Modelos | Probe | Tools | Servido | ms | Cuota | Detalle |
|---|---|---|---|---|---|---|---|
| omniroute/gratuito | ok (1815) | ok | ok | openrouter/free | 1315 | sin señal  | - |
| omniroute/calidad | ok (1815) | ok | ok | claude-sonnet-4.5 | 1879 | sin señal  | - |
| omniroute/blog | ok (1815) | ok | ok | claude-haiku-4.5 | 1213 | sin señal  | - |
| omniroute/codigo | ok (1815) | ok | ok | qwen3-coder-next | 944 | sin señal  | - |

## ollama_local

| Modelo | Texto | Tools | ms |
|---|---|---|---|
| mistral-nemo:12b | None | error | None |
| qwen2.5:3b | None | error | None |
| llama3.1:8b | None | error | None |
| nomic-embed-text | None | error | None |
| qwen2.5:7b | None | error | None |

## omniroute_snapshot `/api/combos` sha256=`3f83b5fa2800036b…`

| Combo | Modelos | Ollama local |
|---|---:|---|
| static-best-free | 220 | - |
| gratuito | 8 | - |
| calidad | 7 | - |
| blog | 6 | - |
| codigo | 5 | - |

## fallback_probe (combo efímero)

Resultado: **ok** · probe_http=200 · served=openrouter/free · tools=ok · limpieza_ok=True

## clients

- hermes_local: fallback=['auto/best-free'] ollama=False
- hermes_remoto: default=calidad fallback=['gemini-3.5-flash', 'gemini-3.5-flash-lite', 'auto', 'qwen2.5:3b']
- opencode_models: 476 (smoke=True)

Sin valores de claves: solo nombres y presencia. Fuente: probes reales.
