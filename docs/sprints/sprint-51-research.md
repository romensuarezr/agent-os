# Research Sprint 51 — Verificación E2E de la pila de inferencia gratuita

> **Fecha**: 2026-12-11
> **Fuente**: Mixta — SearXNG (consultas web reales) + activos internos (PR #5, runbooks y scripts del core)
> **Nota de honestidad**: SearXNG devolvió algunos enlaces de agregadores como redirecciones
> (`http:///go/v1/...`). Se descartaron y aquí solo se listan URLs canónicas y verificables.
> La fuente de verdad del sprint no es la web: son los probes reales contra las pasarelas.

## Descubrimientos Scout (por tarea)

### T-263 — Validar harness E2E e inventario de objetivos

- **Consulta Scout**: `inference gateway model verification tool calling`
- **Resultado OSS**: sin repositorios ≥500⭐ relevantes para un probe E2E de varias capas.
  Los paquetes npm detectados (`@lovable.dev/ai-gateway`, `@oh-my-pi/pi-ai`) son SDKs de
  cliente, no arneses de verificación con cuota, tool calling y redacción.
- **Activo interno**: `scripts/ops/inference-e2e.sh` y `.agents/skills/inferencia-gratuita/SKILL.md`
  existen en el PR #5 (abierto, no mergeado).
- **Decisión**: reutilizar el harness interno y endurecerlo. **Desarrollo a medida justificado**:
  el contrato exige capas directas/FreeLLMAPI/OmniRoute, cabeceras de cuota, redacción de
  claves y validación de tool calls con argumentos; ninguna librería genérica cubre ese contrato.

### T-264 — Corrida capa 1 (APIs directas)

- **Consulta Scout**: `LLM API quota rate limit headers probe`
- **Resultado OSS**: `express-rate-limit`, `p-ratelimit` y `rate-limiter-flexible` son
  middleware/clientes de rate limiting, no sondas de cuota de proveedores.
- **Decisión**: parsear directamente `x-ratelimit-*` y `retry-after` en el harness interno.
  Sin dependencia nueva.

### T-265 — Capa 2 (FreeLLMAPI unificado)

- **Consulta Scout**: `FreeLLMAPI unified API gateway free models`
- **Resultado OSS**: `tashfeenahmed/freellmapi` (upstream del servicio desplegado), guía de
  Better Stack y documentación de la comunidad.
- **Decisión**: la instancia desplegada es la fuente de verdad. Se reutilizan
  `scripts/ops/freellmapi-review.sh` y el harness interno; no se integra una librería nueva.

### T-266 — Capa 3 (combos OmniRoute)

- **Consulta Scout**: `OmniRoute AI gateway combos tool calling`
- **Resultado OSS**: `ChrisCompton/omniroute` (upstream), documentación oficial y guías de
  terceros sobre combos y tool calling.
- **Decisión**: usar la instancia desplegada y `scripts/ops/omniroute-review.sh`; el probe
  real manda sobre la documentación. Sin dependencia nueva.

### T-267 — Capa 4 (clientes y fallback de Hermes)

- **Consulta Scout**: `ollama tool calling support`
- **Resultado OSS**: `langchain4j/langchain4j` (13.502⭐, Apache-2.0),
  `cohesion-org/deepseek-go` (357⭐, MIT), `llm-guy/jarvis` (343⭐, sin licencia);
  npm `ollama-ai-provider-v2` v4.1.0. Son SDKs/clientes, no sustituyen el probe del modelo.
- **Decisión**: no integrar librería. Probar `qwen2.5:3b` con el harness y exigir una
  `tool_call` válida. La lista pública de modelos compatibles es orientativa, no una garantía
  para esta instancia y este prompt.

## Investigación Técnica y Fuentes

### T-263 — Harness e inventario de objetivos

- **Activo interno inspeccionado**: `scripts/ops/inference-e2e.sh` (PR #5, 361 líneas),
  `.agents/config/freellmapi-providers.yaml`, `scripts/ops/freellmapi-review.sh`,
  `scripts/ops/omniroute-review.sh`.
- **Patrón extraído**: el harness lee la clave del entorno por nombre (`key_env`), nunca la
  imprime; redacta valores con patrón `KEY|TOKEN|SECRET|PASSWORD`; soporta `--dry-run`,
  `--json`, `-o`, `--tools` y `--layer`.
- **Adaptación requerida**:
  - Añadir un `--max-tokens` configurable y usar ≥256 en los probes; con `max_tokens` bajo,
    un modelo con razonamiento puede devolver `content` vacío y parecer roto.
  - Validar el enmascarado de `base_url` (el actual conserva el primer y último octeto de una
    IPv4; el informe debe usar marcadores, no IPs parciales).
  - Confirmar que el YAML de objetivos (`provider`, `base_url`, `key_env`, `model`,
    `quota_known`, `quota_period`, `quota_renews`) se parsea sin dependencias YAML.
- **Decisión**: T-263 es prerequisito técnico; su salida es el YAML de objetivos y la evidencia
  de dry-run/redacción, no una corrida real.

### T-264 — Cabeceras de cuota y tool calling

- **Query SearXNG**: `OpenAI compatible API rate limit headers x-ratelimit-remaining retry-after`
- **Enlaces reales devueltos**:
  - [Troubleshooting API rate limits and 429 errors — OpenAI Help Center](https://help.openai.com/en/articles/5955604-troubleshooting-api-rate-limits-and-429-errors)
  - [429 Too Many Requests: What It Means, When to Retry (2026) — Ofox](https://ofox.ai/blog/429-too-many-requests-rate-limit-exceeded-when-to-retry-2026/)
  - Documentación oficial de OpenAI citada por SearXNG mediante redirect; URL canónica:
    <https://platform.openai.com/docs/guides/rate-limits>
- **Decisión técnica**: normalizar `x-ratelimit-*` y `retry-after`; si el proveedor no expone
  ninguna cabecera, el informe dice **«sin señal»** y no se inventa cuota. Un `429` con
  `retry-after` detiene el probe de ese objetivo y se registra el momento de renovación.
- **Criterio de tool calling**: `tool_calls[0].function.name == "eco"` y
  `arguments.valor == 42`; una respuesta de texto sin `tool_calls` se clasifica
  `no-tool-call`, no como éxito.

### T-265 — FreeLLMAPI: catálogo, `auto` y búsqueda

- **Query SearXNG**: `FreeLLMAPI unified API gateway free models`
- **Enlaces reales devueltos**:
  - [tashfeenahmed/freellmapi — GitHub](https://github.com/tashfeenahmed/freellmapi)
  - [FreeLLMAPI: One Endpoint for 28 Free LLM Providers — Better Stack](https://betterstack.com/community/guides/ai/freellmapi/)
- **Activo interno inspeccionado**: `.agents/config/freellmapi-providers.yaml` (43 proveedores,
  44 entradas con Custom) y `docs/runbooks/freellmapi-configuracion.md`.
- **Decisión técnica**: listar `/v1/models`, probar `auto` y el endpoint de búsqueda; el diff
  se hace contra la capa 1 (fuente de verdad) y contra el YAML. Los proveedores con
  `infisical_var: <NOMBRE_EN_INFISICAL>` se contrastan con los nombres reales de `/shared`;
  si no hay nombre verificado, se mantiene la marca pendiente, no se inventa.

### T-266 — OmniRoute: combos y fallback

- **Query SearXNG**: `OmniRoute AI gateway combos tool calling`
- **Enlaces reales devueltos**:
  - [ChrisCompton/omniroute — GitHub](https://github.com/ChrisCompton/omniroute)
  - [The Free AI Gateway — OmniRoute Docs](https://omniroute.hagicode.com/en-US/)
- **Activo interno inspeccionado**: `docs/runbooks/omniroute-configuracion.md` y
  `scripts/ops/omniroute-review.sh`.
- **Estado de partida**: `mistral-nemo:12b` ya fue retirado hoy de `gratuito`, `calidad` y
  `blog`; los tres combos se probaron OK después. El runbook aún lo menciona en varios combos,
  así que T-266 debe contrastar la API con la documentación y corregir el runbook.
- **Decisión técnica**: verificar por API que ningún combo de producción (`gratuito`, `calidad`,
  `blog`, `codigo` y cualquier otro) contiene Ollama; probar cada combo con `--tools`, registrar
  modelo servido y latencia, y forzar un fallback controlado. Solo si la API muestra Ollama en un
  combo: snapshot de la configuración, retirada, prueba de los combos y rollback si falla.
  Ningún combo puede cerrar con un modelo sin tool calling verificado.

### T-267 — Hermes, OpenCode y el fallback Ollama

- **Query SearXNG**: `Ollama qwen2.5 3b tool calling support`
- **Enlaces reales devueltos**:
  - [Tool calling — Ollama docs](https://docs.ollama.com/capabilities/tool-calling)
  - [qwen2.5 — Ollama library](https://ollama.com/library/qwen2.5)
  - [Which Ollama Models Support Tool Calling? — BetterClaw](https://www.betterclaw.io/blog/ollama-models-tool-calling-support)
  - [MRaviteja/qwen2.5-3b-toolcalling — Hugging Face](https://huggingface.co/MRaviteja/qwen2.5-3b-toolcalling)
  - [Ollama now supports tool calling with popular models — HN](https://news.ycombinator.com/item?id=41291425)
- **Lectura**: qwen2.5 figura entre las familias con soporte de tool calling y Ollama documenta
  la capacidad; pero el comportamiento varía por tamaño, plantilla y prompt. La única prueba
  válida es la llamada real con argumentos correctos.
- **Activo interno inspeccionado**: `docs/runbooks/hermes-vps-runbook.md` y el borrador de
  `.agents/skills/inferencia-gratuita/SKILL.md` (PR #5).
- **Decisión técnica**: probar `ollama/qwen2.5:3b` con `--tools`. Si no emite una tool call
  válida, crear backup de `~/.hermes/config.yaml`, retirarlo de la cadena de fallbacks de
  Hermes y documentar el cambio en el informe y en la skill. No se toca OpenCode.

## Riesgos y límites del research

- La web no puede demostrar qué modelo sirve cada combo hoy: el catálogo es dinámico y el
  proveedor puede cambiar el modelo servido. Por eso el sprint mide, no asume.
- Los probes deben ser secuenciales y con presupuesto acotado; no se harán barridos masivos.
- Sin valores de claves en este documento ni en los informes: solo nombres de variable.
