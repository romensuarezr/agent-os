# OmniRoute: configuración y revisión

- **Fecha de la configuración recogida:** 2026-12-11
- **Próxima revisión:** 2026-12-18 (compresión; ver §9)
- **Alcance:** estado verificado tras la sesión de configuración pestaña a
  pestaña del 2026-12-11. Este documento no contiene secretos, IPs privadas
  ni hostnames internos: el nodo se cita como `<nodo-inferencia>` y las
  claves viven solo en el gestor de secretos / en el propio panel.

## 1. Despliegue

- OmniRoute **v3.8.55** en Docker en `<nodo-inferencia>`, imagen `latest`.
- La imagen `latest` **no trae Chromium/Playwright**, lo que bloquea los
  proveedores web que necesitan navegador: Gemini Web, DuckDuckGo AI Chat y
  Cloudflare AI Playground.
- Decisión pendiente: cambiar a la imagen `latest-web` o instalar el
  navegador en la imagen actual. Antes de recrear el contenedor, hacer
  backup del volumen `omniroute-data` (montado en `/app/data`); una
  recreación puede aplicar migraciones y el rollback exigiría restaurar el
  volumen anterior perdiendo los cambios posteriores.

## 2. Proveedores verificados

Criterio permanente: **solo modelos gratuitos verificados en los combos**.

| Proveedor | Estado / notas |
|---|---|
| Mistral | Verificado |
| AI Horde | Verificado, sin clave; fuera del combo diario por su contexto corto |
| Groq | Verificado |
| SambaNova | Verificado |
| OpenRouter | Verificado; en combos solo el router de modelos gratuitos |
| Context7 | Verificado (búsqueda de documentación, no chat) |
| Ollama local | Vía nombre de servicio Docker `http://ollama:11434/v1` (desde el contenedor no se alcanza el anfitrión por localhost ni por la IP de la red privada). Modelos: `mistral-nemo:12b`, `qwen2.5:7b`, `qwen2.5:3b`, `llama3.1:8b`, `nomic-embed-text` |
| Kiro | OAuth; Sonnet/Haiku 4.5, GLM-5, DeepSeek V3.2, Qwen3 Coder Next, GPT OSS 120B. El panel lo marca descontinuado y fuera de combos automáticos, pero funciona |
| Kilo Code | OAuth; **solo** el router gratuito está verificado como gratuito, ningún otro modelo suyo entra en combos |
| WorkBuddy | OAuth; modelo `hy4flash-free` verificado |
| NVIDIA NIM | Cuota de prueba. Nemotron 3 Ultra responde; GPT OSS 20B y Gemma 4 devolvieron **410 (fin de vida)** |
| Cohere | Cuota de prueba. Command R7B responde |

### OAuth: resultados de la sesión

- Útiles y conectados: **Kiro, Kilo Code, WorkBuddy**.
- **Zed** y **Cline**: bloqueados en el pegado manual de la URL de retorno
  (contiene token; nunca compartirla por chat). Sin modelo gratuito
  verificado; Cline además advierte de que el uso vía proxy no está
  autorizado.
- **Qoder**: exige variables OAuth en el servidor o un PAT creado por el
  usuario y pegado en el panel.
- **Command Code**: exige suscripción. Fuera salvo pago.
- **Freebuff**: conectado, pero sin modelo marcado gratuito y con riesgo de
  suspensión de la cuenta por uso vía proxy. Fuera de combos salvo decisión
  expresa.
- **Antigravity CLI**: saltado por decisión del usuario (sesión de terceros
  no oficial, permiso amplio y riesgo para la cuenta de Google).
- **GitHub Copilot** (cuenta de estudiante): para el final del trabajo de
  proveedores.

## 3. Combos

Estrategia **Priority** en todos. Sin combo por defecto: cada cliente pide
el combo por nombre. Contextos declarados explícitamente (el contexto
calculado era el mínimo de los modelos y recortaba combos enteros):

- `gratuito`, `blog`, `codigo`: **128000** tokens.
- `calidad`: **131072** tokens.

Orden final (de mayor a menor prioridad; cuotas generosas primero y modelos
escasos o de prueba en posiciones bajas para no quemarlos):

- **gratuito** (uso diario): Groq GPT OSS 120B → SambaNova DeepSeek-V3.2 →
  OpenRouter free → Kilo free → Mistral Small 4 → Kiro Sonnet 4.5 → NVIDIA
  Nemotron 3 Ultra → Ollama `mistral-nemo:12b` → WorkBuddy `hy4flash-free`.
- **calidad** (complejo; principal de Hermes): Kiro Sonnet 4.5 → Groq GPT
  OSS 120B → SambaNova DeepSeek-V3.2 → OpenRouter free → Kilo free →
  Mistral Small 4 → NVIDIA Nemotron 3 Ultra → Ollama `mistral-nemo:12b`.
  Nota: Haiku 4.5 desapareció de este combo durante la edición y el usuario
  aceptó el orden resultante tal cual.
- **blog** (editorial): SambaNova DeepSeek-V3.2 → Groq GPT OSS 120B →
  Mistral Small 4 → Kiro Haiku 4.5 → OpenRouter free → Ollama
  `mistral-nemo:12b` → Cohere Command R7B.
- **codigo**: Kiro Qwen3 Coder Next → Groq GPT OSS 120B → SambaNova
  DeepSeek-V3.2 → Kilo free → OpenRouter free.
- **static-best-free**: preexistente (~220 modelos, incluye proveedores
  rotos), sin tocar; pendiente decidir si se retira.

## 4. Resiliencia (bloques A–G aplicados)

- **A. Bloqueo de modelos:** activado para 403/404/410/429/502/503/504;
  espera base 30 s, enfriamiento máximo 300 s, backoff exponencial con
  máximo 5 pasos.
- **B. Cola y ritmo:** 40 peticiones/min, intervalo mínimo 500 ms,
  concurrencia 4 por conexión/ámbito de cuota y 8 global de upstream.
- **C. Espera por cuota compartida:** máximo 30 s por intento, 3 intentos,
  90 s de espera total, con espera en servidor activada.
- **D. Circuit breaker:** proveedores con clave API, umbral de fallo 8,
  degradación 5, reset 60 s; el enfriamiento OAuth usa los *retry hints*
  del upstream.
- **E. Salud de credenciales:** comprobación cada 15 min (puede consumir
  cuota; aceptado por el usuario).
- **F. Preferred account failover:** activado, timeout por defecto 10 s, sin
  overrides por proveedor/modelo.
- **G. Desactivación automática de cuentas bloqueadas:** activada solo para
  cuentas de login/suscripción, umbral 3 fallos.

## 5. Compresión de contexto

Activada el 2026-12-11 en modo suave, a revisar el 2026-12-18 (§9):

- Umbral de activación: **4000 tokens**. Ojo: el prompt de sistema y las
  herramientas de un agente ya superan ese umbral, así que la compresión
  puede entrar desde el primer turno; el ahorro y el riesgo se concentran
  en el historial y en las salidas de herramientas.
- Motores activados: session-dedup, lite, caveman, RTK y CCR. **Flujo
  efectivo declarado por el panel: `session-dedup → ccr → lite`** (RTK y
  Caveman están activados como motores pero fuera del flujo efectivo).
- Protecciones activas: se preservan siempre el prompt de sistema, el
  último mensaje del usuario, los bloques de código y las lecturas de
  fichero; afinidad de caché activada.
- Prueba en Compression Studio con un log/diff sintético corto: ~0,5 % de
  ahorro y sin rechazos de fidelidad. El beneficio, si lo hay, debe verse
  en historiales largos y salidas de herramientas por encima del umbral.

## 6. Caché y ajustes generales

- **Caché semántica:** TTL 120 min, máximo 1000 entradas, **modo estricto
  (solo temperatura 0) mantenido** y sin capa vectorial, a propósito: una
  respuesta servida por similitud en tareas de agente puede devolver el
  resultado de una tarea parecida pero distinta. Llevaba 0 aciertos de 346.
- **Prompt caching del proveedor:** funciona muy bien (Sonnet 4.5 con
  96,9 % de eficiencia, ~13,96 $ estimados ahorrados); no hay control de
  `cache_control` en el panel, viene del proveedor.
- **Caché de catálogo** `/v1/models`: TTL 60 s, sin interruptor propio en
  la UI.
- **Repetición de razonamiento:** fija en la UI, TTL 2 h / 2000 entradas,
  sin campo editable.
- **SQLite:** caché de 32 MB, agregación de datos diaria con retención
  cruda de 7 días.
- **Copias:** conservar 20, eliminar las de más de 30 días. Copia manual
  creada el 2026-12-11 15:17 (62,3 MB) tras todos los cambios del día.

## 7. Seguridad

- Login del panel y clave API para `/v1/*` exigidos; bloqueo tras 5
  intentos fallidos durante 15 min; sesión de 24 h.
- Servidor MCP **deshabilitado** (activarlo solo con scopes de solo
  lectura). Sin ajuste de enmascaramiento PII en la UI.
- Existe un token de administración sin caducidad ni uso registrado y una
  clave de cliente amplia sin límite ni caducidad. Limitarlos queda
  **aplazado**: la clave se comparte entre clientes y limitarla a los
  cuatro combos rompería el modelo `auto/coding:free` de OpenCode. La
  pasada correcta es crear claves por cliente y limitar cada una.
- **No activar «solo localhost»**: los clientes llegan por la red privada
  y se quedarían fuera.
- Ningún valor de clave o token se recoge en este repo.

## 8. Banderas de funciones

27 activas de 154 tras la sesión. Activadas el 2026-12-11:

- `CLAUDE_CACHE_TAIL_TTL_1H` (prompt caching de Claude a 1 h)
- `COMBO_STREAM_CHECKPOINT_ENABLED` y `STREAM_RECOVERY_ENABLED`
  (reanudar/recuperar streams cortados)
- `EMPTY_STREAM_SIBLING_RECOVERY_ENABLED` y `FLUSH_EMPTY_RETRY_ENABLED`
  (turnos vacíos en streaming)
- `COOLDOWN_RETRY_SKIP_REFUSALS_ENABLED` y
  `MODEL_AVAILABILITY_EVIDENCE_ENABLED` (no reintentar modelos retirados
  403/410)
- `QUOTA_DAILY_REVALIDATION` y `CREDENTIAL_HEALTH_RETEST_AUTO_DISABLED`
  (recuperar cuotas/credenciales bloqueadas sin intervención)

Desactivada: `ARENA_ELO_SYNC_ENABLED`. El filtro de capacidades y la
redacción PII quedan apagados a propósito (metadatos erróneos podrían
rechazar destinos válidos; la redacción puede alterar textos). Las banderas
peligrosas (revelar claves, desactivar verificación TLS, desactivar
comprobaciones de contexto) siguen apagadas.

## 9. Clientes

- **Hermes:** principal `calidad` vía proveedor personalizado de OmniRoute;
  fallbacks Gemini Flash → Gemini Flash Lite → FreeLLMAPI `auto` → Ollama
  `qwen2.5:3b`. Failover probado. El radar del blog **no** usa el modelo
  de Hermes (llama a Gemini directamente), así que cambiar Hermes no
  cambia la generación del blog.
- **OpenCode** (local): modelo por defecto `auto/coding:free`; sus
  contextos declarados localmente aún no están sincronizados con los
  nuevos 128k/131k de los combos.

## 10. Revisión del 2026-12-18

Objetivo: decidir si la compresión se mantiene, se endurece o se revierte,
y comprobar cómo ha ido la semana. **No cambiar configuración en la
revisión sin confirmación del usuario.**

1. En `<nodo-inferencia>`, generar el resumen de logs de la semana:

   ```sh
   scripts/ops/omniroute-review.sh -o /tmp/omniroute-review-2026-12-18.md
   ```

   El script es de solo lectura: recoge estado/health del contenedor y
   logs de Docker de los últimos 7 días (variables `OMNIROUTE_CONTAINER` y
   `OMNIROUTE_DAYS`), y produce un Markdown con conteos de errores por
   código (403/404/410/429/502/503/504), menciones de compresión,
   fallbacks/cooldowns y las últimas líneas de error con cualquier
   token/clave redactado. Con `--logs-file <fichero>` lee un fichero de
   logs en vez de Docker (útil para probar o para logs exportados).
2. Contrastar con el panel: ahorro de compresión, aciertos de caché,
   errores por proveedor y si las credenciales bloqueadas se recuperaron
   solas (revalidación diaria).
3. Preguntar por la experiencia real: ¿Hermes perdió detalle en tareas?,
   ¿algún agente de código falló por contexto?, ¿se agotó alguna cuota a
   mitad de trabajo?
4. Decidir con el usuario: mantener, endurecer (p. ej. meter RTK/Caveman
   en el flujo efectivo) o revertir la compresión. Anotar la decisión y
   la fecha en este runbook.

## 11. Pendientes

- **FreeLLMAPI:** configurado por el usuario el 2026-12-11; verificar en
  qué combos entra y con qué posición.
- Zed/Cline (pegado manual de URL de retorno), Qoder (variables en
  servidor o PAT).
- Reparar credenciales: Cloudflare Workers AI (Account ID), OpenCode Zen
  (clave), Gemini AI Studio (clave nueva), Cerebras (saldo/plan).
- Imagen con navegador (`latest-web` o instalar Chromium), con backup
  previo del volumen; después re-probar Gemini Web, DuckDuckGo AI Chat y
  Cloudflare Playground, y la fase de cookies.
- Más APIs gratuitas por registrar (SiliconFlow, ModelScope y otras del
  catálogo), siempre verificando qué modelos son realmente gratuitos
  antes de meterlos en combos.
- GitHub Copilot de estudiante, al final.
- Claves por cliente y limitación del token de administración y de la
  clave compartida (§7).
- Sincronizar los contextos declarados en OpenCode con 128k/131k y
  reconsiderar su modelo por defecto.
- Decidir si se retira `static-best-free`.
- Dos jobs semanales de Hermes rotos por `base_url` sin provider
  explícito: arreglo aparte y pequeño.
