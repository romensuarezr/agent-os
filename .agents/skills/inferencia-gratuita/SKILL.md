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

Datos verificados el 2026-12-11 salvo donde se marque pendiente de la
primera corrida E2E (`docs/sprints/sprint-inferencia-e2e.md`).

- **OmniRoute** (`http://<nodo-inferencia>:20128/v1`, clave
  `OMNIROUTER_API_KEY` en Infisical `/shared`): combos solo con modelos
  gratuitos verificados. Sin combo por defecto: pedir el combo por nombre.
- **FreeLLMAPI** (`http://<nodo-inferencia>:3001/v1`, clave
  `FREELLMAPI_API_KEY`): 42/108 proveedores, 216 modelos en cadena,
  `auto` con estrategia «El más fiable» y búsqueda web
  (Tavily > Exa > Firecrawl > Linkup > Brave > Parallel > Keenable).
  Inventario en `.agents/config/freellmapi-providers.yaml`.
- **Ollama local** en el nodo de inferencia: ⚠️ el modelo local ya
  demostró que no sirve para llamar a herramientas. Retirado de los combos
  de OmniRoute y prohibido en combos y fallbacks de agentes hasta probar
  tool calling modelo a modelo en la corrida E2E. Válido solo para texto
  sin herramientas y embeddings, nunca como respaldo de un agente.

## Qué combo usar cuándo

| Uso | Combo | Contexto declarado |
|---|---|---|
| Conversación y tareas de Hermes | `calidad` | 131072 |
| Uso general, cuota amplia primero | `gratuito` | 128000 |
| Editorial / blog | `blog` | 128000 |
| Código / agentes locales | `codigo` | 128000 |
| Búsqueda web | FreeLLMAPI search | — |
| Texto sin herramientas / embeddings | Ollama local | según modelo |

Hermes ya usa `calidad` con fallbacks Gemini Flash → Flash Lite →
FreeLLMAPI `auto`. Los combos ya no cierran con Ollama: un modelo que no
llama a herramientas deja al agente sin poder actuar justo cuando todo lo
demás falló. No cambies ese orden sin datos de la corrida E2E.

Pendiente de verificar en la primera corrida E2E: modelo realmente servido
por cada combo, latencias reales, fallback forzado, endpoint exacto de
búsqueda de FreeLLMAPI y entrada de FreeLLMAPI en los combos de OmniRoute
(posiciones propuestas, sin aplicar: `gratuito` 3.º, `calidad` penúltimo,
`blog`/`codigo` 4.º).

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
