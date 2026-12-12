# T-271 — FreeLLMAPI free-only, OmniRoute y OpenRouter

> **Diseño macro aprobado en planning**  
> **[APROBADO_EN_PLANNING]**

## Contexto

Sprint 52 — Actualización determinista del stack. Carril 2 (cerrar T-265). Independiente de T-269.

## Objetivo

Cerrar T-265: FreeLLMAPI `/v1/models` + `auto` + búsqueda, reimporte solo gratuitos en OmniRoute y verificación del límite real de OpenRouter por headers.

## Desglose técnico

### 1. Inventario FreeLLMAPI

- Ejecutar `scripts/ops/freellmapi-review.sh` con `--layer freellmapi --tools`.
- Capturar resultado `/v1/models`, probe `auto`, búsqueda si `FREELLMAPI_SEARCH_URL` está definida.
- Diff contra capa 1 y contra YAML en `inference-targets.yaml`.

### 2. Reimporte free-only OmniRoute

- En OmniRoute, activar «Import only free models» y reimportar FreeLLMAPI.
- Verificar conteo y que no entren modelos sin marca de gratis.
- Si el reimporte es solo GUI, documentar el paso exacto y usar el panel con el operador; no inventar endpoints.
- Snapshot del combo `gratuito` y del volumen `omniroute-data` antes de cambiar posiciones.

### 3. Límite real de OpenRouter

- `GET /api/v1/key` para leer `is_free_tier`, `limit`, `usage`, `limit_remaining` y `rate_limit.requests`.
- Probe free con `--tools` para capturar cabeceras `x-ratelimit-*`.
- Si `is_free_tier=false` y `rate_limit.requests=1000`, documentar 1000 RPD.
- Si no, documentar 50 RPD y ajustar el combo.
- Nunca se imprime la clave.

## Criterios de done (de T-265, absorbidos en T-271)

- [x] `/v1/models`: conteo y diff vs capa 1/YAML escritos. (220 modelos; ver digest T-271)
- [x] `auto` probado con `--tools` (servido, latencia, cuota). (`poolside/laguna-xs-2.1`, 1214 ms, tools OK)
- [x] Búsqueda: sin verificar con motivo (variable ausente en entorno y bóveda); no fijada.
- [x] Reimporte free-only en OmniRoute documentado (GUI con snapshot previo; conteo actual 1810 incluye pago).
- [x] Verificación del límite real de OpenRouter documentada (`is_free_tier=false`; 1000 RPD free por headers 429).
- [x] Cero secretos; deliberación sin ESCALADO.
- [ ] T-265 se cierra solo con evidencia completa.

## Anomalías → abortar a humano

401/403 en FreeLLMAPI, 429 con `retry-after`, cambio inesperado de catálogo que invalide capa 1.


## Caja de archivos

Autorizados para modificar/ejecutar (según desglose técnico e insumos):

- `scripts/ops/freellmapi-review.sh` — Inventario y diff FreeLLMAPI (`/v1/models`, probe `auto`, `--tools`).
- `scripts/ops/omniroute-review.sh` — Revisión OmniRoute (`gratuito`) y posición en combo.
- `.agents/config/inference-targets.yaml` — Capa 1 YAML de referencias de proveedores (capa `1`).

> **Regla de umbral**: 3 archivos ≤ `direct` forzado. Scrips ejecutados, YAML + runbooks consultados como fuentes; solo se marcan para modificación los que requieren actualización tras scout/evidencia.

## Habilidades relevantes
- `inferencia-gratuita`: criterio «solo gratuitos verificados», posiciones de proveedor y contraste con YAML capa 1.
- `brevo-transactional-email`: no aplica (sin SMTP en este sprint).
- `skill-inspector`: no aplica (auditoría skills autoevaluada sin cambios).

> **Cláusula de skills**: cada skill declarada debe tener regla aplicada explicitamente citada en el plan o declararse "no aplica" con motivo fundado.

## Relación con otras tareas

- **T-270**: independiente (carril 2).
- **T-272**: depende de FreeLLMAPI y OmniRoute actualizados.

## Riesgos

- **Reimporte solo GUI**: si no hay API para activar «Import only free models», documentar paso exacto y usar el panel con el operador.
- **OpenRouter sin clave**: probe con credenciales vacías o sin clave; capturar cabeceras de respuesta.

## Insumos

- `docs/runbooks/freellmapi-configuracion.md`: 42/108 proveedores, 220 modelos de chat, «Importar solo modelos gratuitos» pendiente.
- `docs/runbooks/omniroute-configuracion.md`: `gratuito` = Groq GPT OSS 120B → SambaNova DeepSeek-V3.2 → OpenRouter free → Kilo free → Mistral Small 4 → Kiro Sonnet 4.5 → NVIDIA Nemotron 3 Ultra → Ollama → WorkBuddy.
- `scripts/ops/freellmapi-review.sh`, `scripts/ops/omniroute-review.sh`, `scripts/ops/inference-e2e.sh`.

## Notas

- Cero valores de secretos en la salida. Claves solo vía `infisical run` o `INFISICAL_TOKEN`.
- Si falta cualquiera de los 4 items, T-265 sigue ⚠️ hasta T-271 aporte la evidencia completa.

## Estado

**En ejecución** (T-271)
