# FreeLLMAPI — configuración (2026-12-11)

Estado verificado el 2026-12-11 en el panel de FreeLLMAPI, puerto 3001 del
`<nodo-inferencia>`. Complementa a `freellmapi-vps-runbook.md` (despliegue) y a
`omniroute-configuracion.md` (router que lo consume). Inventario versionado en
`.agents/config/freellmapi-providers.yaml`; revisión con
`scripts/ops/freellmapi-review.sh`.

> Repo público: sin IPs privadas ni valores de claves. Las claves viven en
> Infisical `/shared` y se referencian solo por nombre de variable.

## Estado general

- 42 de 108 proveedores configurados; 43 proveedores y 44 claves en la
  lista (Custom cuenta como proveedor con 2 claves). Todos los interruptores
  de proveedor activados.
- Modelos: chat 220 en la cadena de reserva, imagen 10, audio 28 TTS y
  18 STT, embeddings 34 familias, decisión 9, búsqueda 8 motores.
- Presupuesto de cuota: 631,9 M de 647,4 M de tokens restantes.
- Analíticas de 30 días: 2.621 peticiones, 61,1 % de éxito, latencia media
  9.217 ms, p95 44.102 ms. Flojos: Mistral 21,2 % y Google AI Studio
  66,5 % de éxito.

## Proveedores de búsqueda (9)

Tavily, Exa, Firecrawl, Linkup, Parallel, Keenable, Brave Search, Outcrawl
y TinyFish.

Orden de prioridad en Modelos → Search: Tavily > Exa > Firecrawl > Linkup >
Brave > Parallel > Keenable > SerpSearch.

Salvedades:

- SerpSearch aparece en Search sin clave y no está en `/keys`. SerpApi,
  registrada el 2026-12-11, **no** es SerpSearch.
- Outcrawl y TinyFish están en `/keys` pero no aparecen entre los motores de
  Search.
- Linkup avisó de saldo bajo a los 4 minutos de crear la cuenta, pese a
  anunciar 5 €/mes. No recargar: no cuenta como gratuito fiable hasta
  verificar el saldo real.

## Proveedores de modelos (34)

Kenari, KiosAPI, HAL-X, AI SENSE, classifier.dev, Tanod, IteraCompute,
Typhoon, Plugsky, Google AI Studio, Groq, Cerebras, ElectronHub,
NVIDIA NIM, Mistral, OpenRouter, Cohere, Zhipu AI, Kilo Gateway,
OVH AI Endpoints, HuggingFace Router, Agnes AI, Routeway, BazaarLink,
Aion Labs, Requesty, NaraRouter, SEA-LION, OrcaRouter, UnoRouter,
PowerTokens, cheapllm.shop, AI Horde y Custom.

Problemas conocidos:

- **Custom / SambaNova Cloud**: clave placeholder, 0 % de éxito en 237
  peticiones aunque `/keys` lo marca correcto. Sustituir por la clave real
  de Infisical `/shared` o deshabilitar. Es el fallo silencioso que el
  script de revisión debe detectar.
- **Custom / Ollama Local**: 0,9 % de éxito por incompatibilidad con
  «thinking».
- **KiosAPI e IteraCompute**: únicos sin marca de correctos; comprobar.

## Ajustes

- Estrategia de enrutamiento de `auto`: Equilibrado (fiabilidad 50 % ·
  velocidad 25 % · inteligencia 25 %) pasando a **Fiabilidad** con umbral
  mínimo de fiabilidad del 50 %, confirmado por el usuario el 2026-12-11,
  para que proveedores nuevos sin mediciones no ocupen puestos altos.
- Cadena de reserva «Default» activa con los 220 modelos de chat.
- Sin interruptor de solo-gratuitos: el control es por cadena. Cadena
  «solo gratuitos» propuesta excluyendo ElectronHub, Agnes, Kenari,
  KiosAPI, Tanod, IteraCompute y Linkup (créditos compartidos,
  promocionales o saldo no fiable).
- Compresión desactivada (motores encendidos, el modo manda); «Congelar
  prefijos» activado, correcto para caché de prompt.
- Fusión: conjunto 4 → 3 modelos, juez Auto, estrategia Síntesis. Con 4
  consumía unas 5× cuota por petición.
- MCP y Alias de Claude Code apagados. Mapeos de modelos Claude y Gemini
  en `auto`.

## Integración con OmniRoute

OmniRoute lo consume como proveedor «FreeLLMAPI (local)» vía
`http://freellmapi:3001/v1/responses` (nombre de servicio Docker), modelo
`freellmapi/auto` con contexto declarado 209.600; prueba OK en 2.977 ms.

Pendiente antes de meterlo en combos: activar «Importar solo modelos
gratuitos» en OmniRoute y reimportar (importó 337 modelos, la mayoría sin
marca de gratis). Posiciones propuestas sin aplicar: `gratuito` 3.º,
`calidad` penúltimo, `blog` 4.º, `codigo` 4.º.

## Añadir un proveedor

1. Crear la cuenta gratuita en el proveedor. Sin tarjeta, sin suscripción,
   sin recargas: si pide método de pago, se descarta o va al final de la
   lista.
2. Guardar la clave API en Infisical `/shared`. Nunca en Git, chat,
   documentos ni capturas.
3. Pegar la clave en FreeLLMAPI → `/keys` → «Añadir clave» (la lista
   completa exige bajar con scroll) y comprobar que queda «correctos».
4. Verificar en tráfico real o Analíticas: «correctos» en `/keys` no
   garantiza que funcione (caso SambaNova placeholder).
5. Actualizar `.agents/config/freellmapi-providers.yaml` con nombre, tipo,
   estado, gratuidad/cuota y fecha de alta; la variable de Infisical se
   anota solo por nombre.
6. Ejecutar el script de revisión y revisar el diff de modelos.

## Pendientes priorizados

- Routers «free key» que faltan: AnyAPI, NavyAI, xKiro, LLM.kiwi,
  TokenReply.
- Cuota gratuita diaria/mensual y media/voz, según necesidad.
- Al final o evitar: pago o método de pago, verificación Discord/Telegram/
  teléfono, patrocinadores en respuestas, peticiones registradas y barrera
  regional china (nombre real).

## Script de revisión

```bash
# En el nodo de inferencia, con la clave solo en el entorno:
export FREELLMAPI_BASE_URL="http://<nodo-inferencia>:3001/v1"
export FREELLMAPI_API_KEY="<valor desde Infisical, nunca en Git>"
bash scripts/ops/freellmapi-review.sh --yaml .agents/config/freellmapi-providers.yaml
```

Lista los modelos del endpoint unificado, hace una petición mínima a
`auto`, compara los proveedores del YAML con los modelos servidos y genera
un resumen Markdown con errores redactados. `--models-file <fichero>`
permite probarlo sin red con una respuesta guardada de `/v1/models`.
