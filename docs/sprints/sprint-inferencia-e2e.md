# Sprint: verificación E2E de la pila de inferencia gratuita

Fecha de apertura: 2026-12-11. Estado: armado, pendiente de primera corrida
real donde viven las claves.

## Objetivo

Saber a ciencia cierta qué hay disponible y cómo usarlo. Los routers
(FreeLLMAPI, OmniRoute) muestran lo que creen tener, no lo que realmente
responde; sin prueba E2E los agentes eligen a ciegas.

Evidencia que lo motiva (2026-12-11):

- Una clave placeholder figuraba «correctos» en FreeLLMAPI con 0 % de éxito
  en 237 peticiones reales.
- OmniRoute importó 337 modelos de FreeLLMAPI sin marca de gratuitos en su
  mayoría, con el interruptor de solo-gratuitos desactivado.
- Proveedores «sin comprobar» hasta la primera petición real
  (KiosAPI, IteraCompute).
- El modelo local de Ollama ya demostró que no sirve para llamar a
  herramientas: responde texto, pero un agente que cae a él se queda sin
  poder actuar. Por eso Ollama se retira de los combos de OmniRoute y no
  debe usarse en combos ni fallbacks de agentes hasta probar tool calling
  modelo a modelo; válido solo para texto sin herramientas y embeddings.

## Estado de partida verificado

- FreeLLMAPI (`<nodo-inferencia>:3001`): 42/108 proveedores, 44 claves,
  216 modelos en cadena Default, estrategia `auto` «El más fiable»
  70/15/15 con umbral de fiabilidad 0,5, cuota 631,9 M de tokens restantes.
  Búsqueda: Tavily > Exa > Firecrawl > Linkup > Brave > Parallel > Keenable.
  YAML y runbook en `.agents/config/freellmapi-providers.yaml` y
  `docs/runbooks/freellmapi-configuracion.md` (PR #4, en borrador al abrir
  este sprint).
- OmniRoute (`<nodo-inferencia>:20128`): combos `gratuito`, `calidad`,
  `blog`, `codigo` solo con modelos gratuitos verificados, contextos
  128k/131k. Hermes usa `calidad` con fallbacks Gemini Flash → Flash Lite →
  FreeLLMAPI `auto`. Ollama local retirado de combos y fallbacks de
  agentes por no llamar a herramientas (ver evidencia arriba). Runbook en
  `docs/runbooks/omniroute-configuracion.md`.
- Claves de proveedores en Infisical `/shared`. Nombres verificados:
  `FREELLMAPI_API_KEY`, `OMNIROUTER_API_KEY`. El resto, por confirmar en la
  capa 1.

## Capas de prueba

### Capa 1 — APIs directas vía Infisical (fuente de verdad)

Por cada proveedor con clave en `/shared`: listar modelos del proveedor,
probe mínimo de chat con el modelo gratuito candidato, probe obligatorio
de tool calling (el modelo debe emitir una llamada válida con argumentos
correctos, no solo responder texto) y registrar estado,
latencia, modelo servido y cabeceras de cuota/renovación cuando el proveedor
las dé (`x-ratelimit-*`, `retry-after`, etc.): cuota restante y momento de
renovación si la respuesta lo expone. El YAML de objetivos lleva campos
opcionales `quota_known`, `quota_period` (diaria/mensual/fecha) y
`quota_renews` para contrastar lo declarado con lo observado. Proveedor sin
datos de cuota = «sin señal» en el informe, nunca un valor inventado. Todo lo
demás se contrasta contra esta capa.

Actualiza: YAML de proveedores (estado real por proveedor), lista de claves
muertas o placeholder a sustituir/rotar.

### Capa 2 — FreeLLMAPI unificado

`/v1/models`, probe de `auto` (qué modelo sirve realmente y con qué
latencia), probe de búsqueda y diff contra la capa 1 y contra el YAML:
proveedores registrados que no sirven nada y modelos servidos sin estar en
el YAML.

Actualiza: `.agents/config/freellmapi-providers.yaml`,
`docs/runbooks/freellmapi-configuracion.md`, orden de prioridad de búsqueda.

### Capa 3 — Combos de OmniRoute

Probe de `gratuito`, `calidad`, `blog` y `codigo` con modelo servido y
latencia, incluido probe obligatorio de tool calling por combo (llamada
válida con argumentos correctos a través del combo, no solo texto);
prueba de fallback forzado controlado (fallo inducido en el primer
destino sin tocar producción más allá del probe) y comprobación de que
ningún combo sirve modelos no gratuitos.

Actualiza: `docs/runbooks/omniroute-configuracion.md`, orden de combos si un
destino resulta muerto o lento, decisión de entrada de FreeLLMAPI en combos.

### Capa 4 — Clientes y guía de uso

Hermes y OpenCode contra los combos reales: contexto efectivo, comportamiento
cuando un combo falla y qué combo usar cuándo. Resultado en la habilidad
`.agents/skills/inferencia-gratuita/SKILL.md` y, si aplica, en
`.agents/config/routing-policy.yaml`.

## Herramienta

`scripts/ops/inference-e2e.sh` cubre las capas 1–3:

```bash
infisical run --path=/shared -- bash scripts/ops/inference-e2e.sh \
  --layer all --targets .agents/config/inference-targets.yaml \
  -o informe-e2e.md
```

- `--layer direct|freellmapi|omniroute|all`, `--dry-run` sin red,
  `--json`, `-o <fichero>`, `--tools` para el probe de tool calling.
- La capa directa lee objetivos de un YAML/JSON simple
  (`provider`, `base_url`, `key_env`, `model`), sin secretos: la clave se
  lee del entorno por nombre de variable.
- Complementa a `scripts/agent/check-inference-gateway.sh` (pre-flight de
  una pasarela) y a los scripts de revisión de logs de cada router.

## Límites

- Probes mínimos (`max_tokens` acotado), secuenciales, sin quemar cuota.
- Solo modelos gratuitos verificados; nada de pago ni recargas.
- Sin secretos en informes: solo nombres de variable y presencia; salida
  redactada.
- La corrida real se hace donde viven las claves (Infisical), nunca
  pegando valores en chat, Git o documentos.

## Tareas

1. Inventariar nombres de variable en Infisical `/shared` (solo nombres) y
   crear `.agents/config/inference-targets.yaml` con base URL y modelo
   gratuito candidato por proveedor.
2. Corrida capa 1 completa con `--tools`; marcar proveedores muertos,
   placeholder o de pago encubierto, registrar tool calling por modelo y
   cuota restante/renovación por proveedor (o «sin señal») contrastada con
   lo declarado en el YAML. Incluir los modelos locales de Ollama uno a
   uno antes de plantear su vuelta a cualquier combo.
3. Corrida capa 2 con diff contra capa 1 y YAML; corregir YAML y runbook.
4. Corrida capa 3 con `--tools` y fallback forzado; corregir combos si
   procede. Ningún destino sin tool calling verificado queda en un combo
   de agentes.
5. Verificar el endpoint de búsqueda de FreeLLMAPI y fijar
   `FREELLMAPI_SEARCH_URL` en la documentación.
6. Capa 4: prueba desde Hermes y OpenCode; cerrar la guía de uso en la
   habilidad `inferencia-gratuita` con datos medidos.
7. Probar con `--tools` el fallback final de Hermes (Ollama
   `qwen2.5:3b`): si no emite una tool call válida con argumentos
   correctos, retirarlo de la cadena de fallbacks de Hermes y dejar
   constancia del resultado y del cambio en el informe E2E y en la
   habilidad. Verificar además que ningún combo ni fallback de agente
   cierra con un modelo sin tool calling verificado.
8. Programar la corrida periódica (semanal) y revisión de diferencias.

## Criterios de aceptación

- Informe E2E con estado, latencia y modelo servido por objetivo en las
  tres capas, sin ningún valor de clave.
- Cada proveedor del YAML queda clasificado: sirve / no sirve / sin
  comprobar, con fecha, y con cuota restante y renovación observadas o
  marcadas «sin señal».
- Cada combo de OmniRoute probado con modelo servido identificado,
  tool calling válido a través del combo y fallback demostrado o
  incidencia abierta.
- Modelo sin tool calling verificado queda fuera de combos y fallbacks de
  agentes aunque responda texto; Ollama local marcado no apto para agentes
  hasta esa prueba, válido solo para texto sin herramientas y embeddings.
- Habilidad `inferencia-gratuita` actualizada con datos medidos, sin
  afirmaciones sin verificar.
