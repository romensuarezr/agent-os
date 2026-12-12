---
name: inferencia-gratuita
description: Qué pila de inferencia gratuita hay (FreeLLMAPI, OmniRoute), qué combo usar cuándo y cómo verificar antes de confiar, incluido tool calling. Solo modelos gratuitos verificados; Ollama local no apto para agentes.
---

# Inferencia gratuita (FreeLLMAPI + OmniRoute)

## Cuándo usar

- Elegir endpoint/modelo para una tarea sin gastar cuota de pago.
- Antes de lanzar un agente: verificar que la pasarela responde de verdad.
- Cuando un combo falla y hay que decidir el fallback.

## Qué hay

Datos verificados en la corrida E2E del 2026-12-11 y en la re-ejecución
del 2026-12-12 (`docs/sprints/sprint-51.md`).

- **OmniRoute** (`http://<nodo-inferencia>:20128/v1`, clave
  `OMNIROUTER_API_KEY` en Infisical `/shared`): combos solo con modelos
  gratuitos verificados. Sin combo por defecto: pedir el combo por nombre.
- **FreeLLMAPI** (`http://<nodo-inferencia>:3001/v1`, clave
  `FREELLMAPI_API_KEY`): 42/108 proveedores, 216 modelos en cadena,
  `auto` con estrategia «El más fiable» y búsqueda web
  (Tavily > Exa > Firecrawl > Linkup > Brave > Parallel > Keenable).
  Inventario en `.agents/config/freellmapi-providers.yaml`.
- **Ollama local** en el nodo de inferencia: `qwen2.5:3b` sí emitió una
  tool call válida en la re-ejecución del 2026-12-12 (`tools_http=200`,
  `eco(valor=42)`, ~4,7 s), así que se mantiene como último fallback de
  Hermes remoto. El resto de modelos locales no está verificado. Sigue
  fuera de los combos de OmniRoute. Regla: un modelo local solo entra en
  combos o fallbacks de agentes tras probar tool calling modelo a modelo;
  para texto sin herramientas y embeddings vale cualquiera.

## Qué combo usar cuándo

| Uso | Combo | Contexto declarado |
|---|---|---|
| Conversación y tareas de Hermes | `calidad` | 131072 |
| Uso general, cuota amplia primero | `gratuito` | 128000 |
| Editorial / blog | `blog` | 128000 |
| Código / agentes locales | `codigo` | 128000 |
| Búsqueda web | FreeLLMAPI search | — |
| Texto sin herramientas / embeddings | Ollama local | según modelo |

Hermes remoto usa `calidad` con fallbacks Gemini 3.5 Flash → Flash Lite →
FreeLLMAPI `auto` → `qwen2.5:3b` (tool calling verificado el 2026-12-12).
Hermes local usa `auto` con fallback `auto/best-free`. No cambies ese orden
sin datos nuevos de la corrida E2E.

Verificado en la corrida del 2026-12-11: modelo servido y latencia por
combo, fallback forzado con combo efímero y limpieza, y endpoint de
búsqueda de FreeLLMAPI (`/v1/search`, 5 resultados). Sigue pendiente la
entrada de FreeLLMAPI en los combos de OmniRoute (posiciones propuestas,
sin aplicar: `gratuito` 3.º, `calidad` penúltimo, `blog`/`codigo` 4.º) y la
cuota de los proveedores que no exponen cabeceras («sin señal»).

## Reglas

1. **Solo gratuitos verificados.** Si un modelo no consta gratuito, no va
   en combos ni en tareas desatendidas. Nada de recargas ni métodos de pago.
2. **El panel no es la verdad.** Un proveedor puede figurar «correctos» y
   fallar en tráfico real. Antes de confiar, prueba.
3. **Claves solo por nombre.** Se inyectan con `infisical run --path=/shared`;
   nunca valores en chat, Git, documentos ni informes.
4. **Probes mínimos y secuenciales** para no quemar cuota.
5. **Sin tool calling verificado, fuera de agentes.** Responder texto no
   basta: el modelo debe emitir una llamada válida con argumentos
   correctos. Ollama local queda fuera de combos y fallbacks de agentes
   hasta demostrarlo modelo a modelo.

## Verificar antes de confiar

```bash
# Una pasarela concreta (modelos + probe mínimo)
infisical run --path=/shared -- bash scripts/agent/check-inference-gateway.sh \
  --url http://<nodo-inferencia>:20128/v1 --key-env OMNIROUTER_API_KEY \
  --model calidad --probe --json

# Matriz completa por capas (directas, FreeLLMAPI, combos) con tool calling
infisical run --path=/shared -- bash scripts/ops/inference-e2e.sh \
  --layer all --tools --targets .agents/config/inference-targets.yaml
```

## Cuota y renovación antes de trabajo largo

Antes de lanzar una tarea larga o desatendida, consulta cuota y renovación
con la capa directa del script E2E: captura las cabeceras de rate-limit del
proveedor (`x-ratelimit-*`, `retry-after`) y contrasta con lo declarado en
el YAML de objetivos (`quota_known`, `quota_period`, `quota_renews`).

```bash
infisical run --path=/shared -- bash scripts/ops/inference-e2e.sh   --layer direct --targets .agents/config/inference-targets.yaml
```

Si el informe dice «sin señal», el proveedor no expone cuota: no asumas que
queda margen; elige un destino con señal y cuota suficiente o espera a la
renovación conocida. Un 429 con `retry-after` manda: espera ese tiempo en
vez de reintentar en bucle quemando la cuota de los demás destinos.

## Si un combo falla

1. Repite el probe con `check-inference-gateway.sh` y anota el error
   clasificado (401/403 credencial, 404/410 modelo retirado, 429 cuota,
   5xx proveedor caído).
2. Baja un escalón: `calidad` → `gratuito` → FreeLLMAPI `auto`. Para
   código, `codigo` → `gratuito`. Nunca bajes a Ollama local en una tarea
   de agente: no llama a herramientas.
3. Si el fallo es 401/403 o 410, no reintentes en bucle: es credencial o
   modelo retirado; déjalo anotado para la revisión y sigue con el
   fallback.
4. Actualiza el YAML/runbook correspondiente con lo observado y la fecha.
