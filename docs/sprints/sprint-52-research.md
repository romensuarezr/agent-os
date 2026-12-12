# Research Sprint 52 — Actualización determinista del stack

> **Fecha**: 2026-12-12
> **Fuente**: Mixta — SearXNG (consultas web reales) + activos internos del core + probes deterministas de flota ($0 tokens de inferencia).
> **Nota de honestidad**: SearXNG devolvió varios enlaces de agregadores como redirecciones
> (`http:///go/v1/...`). Se descartaron y aquí solo se listan URLs canónicas y verificables.
> La fuente de verdad del inventario son los probes SSH/Docker/API de esta sesión, no los paneles.

## Evidencia de inventario (probes deterministas, 2026-12-12)

### Matriz de versiones

| Herramienta | Rol de host | Versión actual | Última disponible | Tag / canal | Método de actualización | Estado | ¿Se autoactualiza? |
|---|---|---|---|---|---|---|---|
| Infisical CLI | local (workstation) | `0.45.14` | `0.45.21` | npm `@infisical/cli` | `npm install -g @infisical/cli@<v>` | Sin estado (binario) | No |
| Infisical server | orquestación | `v0.154.6` | `v0.167.26` | `infisical/infisical:v0.154.6` (fijado) | Servicio Coolify, tag fijado | Estado + secretos | No |
| Coolify | orquestación | `4.7.10` | `4.7.10` | `coollabsio/coolify:4.7.10` | Docker Compose (Coolify) | Estado (Postgres) | **Sí** (`is_auto_update_enabled=true`, `21 0 * * *`) |
| n8n | orquestación | `2.0.0` | `3.5.6` | `next` en ejecución; `latest` en definición Coolify | Servicio Coolify | Estado (Postgres) | No |
| Ghost | orquestación | `6.79.0` | `6.83.0` | `ghost:6-alpine` | Servicio Coolify | Estado (MySQL) | No |
| OmniRoute | inferencia | `3.8.55` | `3.8.55` | `latest` | Docker Compose fuera de Coolify | Estado (volumen `omniroute-data`) | No |
| FreeLLMAPI | inferencia | `v0.16.71` | `v0.16.72` | `latest` | Docker Compose fuera de Coolify | Estado (claves cifradas) | No |
| Ollama | inferencia | `0.31.2` | `0.40.22` | `latest` | Docker Compose fuera de Coolify | Estado (almacén) | No |
| Open-WebUI | inferencia | `0.10.2` | `0.14.0` | `main` | Docker Compose fuera de Coolify | Estado (SQLite/DB) | No |
| Qdrant | inferencia | `1.18.2` | `1.20.3` | `latest` | Docker Compose fuera de Coolify | Estado (vector DB) | No |
| Glances | inferencia | `4.5.9` | `5.0.0` | `latest-full` | Docker Compose fuera de Coolify | Sin estado (telemetría) | No |
| SearXNG | orquestación | Rolling (5 semanas) | `2026.12.12-01a122555` | `searxng/searxng` (sin tag) | Servicio Coolify | Sin estado (config) | No |
| homepage | orquestación | `2.10.0` | `2.10.0` | `latest` | Servicio Coolify | Sin estado (config) | No |
| Umami | orquestación | `3.0.3` | `3.5.1` | `ghcr.io/umami-software/umami:3.0.3` (fijado) | Servicio Coolify | Estado (Postgres) | No |
| Twenty | orquestación | `v2.46.0` | `v2.71.0` | `twentycrm/twenty:v2.46.0` (fijado) | Servicio Coolify | Estado (Postgres + Redis) | No |
| Calibre Web Automated | orquestación | `v4.0.8` | `v4.0.8` | `latest` | Servicio Coolify | Estado (config + biblioteca) | No |
| Calibre downloader | orquestación | `v1.8.0` (imagen 7 semanas) | `v1.8.0` | `ghcr.io/calibrain/...:latest` | Servicio Coolify | App sin estado | No |
| Evolution API | orquestación | `2.3.7` | `2.3.8` | `latest` | Servicio Coolify | Estado (Postgres + Redis) | No |
| System packages (apt) | orquestación/inferencia/local | `106/29/12` actualizables | Repos apt | `apt` + `unattended-upgrades` | Estado (SO) | **Sí** (solo seguridad) | No |40.22` | `latest` | Docker Compose fuera de Coolify | Estado (almacén de modelos) | No |
| Open-WebUI | inferencia | `0.10.2` | `0.14.0` | `main` | Docker Compose fuera de Coolify | Estado (SQLite/DB) | No |
| Qdrant | inferencia | `1.18.2` | `1.20.3` | `latest` | Docker Compose fuera de Coolify | Estado (vector DB) | No |
| Glances | inferencia | `4.5.9` | `5.0.0` | `latest-full` | Docker Compose fuera de Coolify | Sin estado (telemetría) | No |
| SearXNG | orquestación | Rolling (imagen de 5 semanas) | `2026.12.12-01a122555` | `searxng/searxng` (sin tag) | Servicio Coolify | Sin estado (config versionada) | No |
| homepage | orquestación | `2.10.0` | `2.10.0` | `latest` | Servicio Coolify | Sin estado (config) | No |
| Umami | orquestación | `3.0.3` | `3.5.1` | `ghcr.io/umami-software/umami:3.0.3` (fijado) | Servicio Coolify | Estado (Postgres) | No |
| Twenty | orquestación | `v2.46.0` | `v2.70.0` (release) / `v2.71.0` (imagen Docker) | `twentycrm/twenty:v2.46.0` (fijado) | Servicio Coolify | Estado (Postgres + Redis) | No |
| Calibre Web Automated | orquestación | `v4.0.8` | `v4.0.8` | `crocodilestick/calibre-web-automated:latest` | Servicio Coolify | Estado (config + biblioteca) | No |
| Calibre downloader | orquestación | Desconocida (imagen de 7 semanas) | `v1.8.0` | `ghcr.io/calibrain/calibre-web-automated-book-downloader:latest` | Servicio Coolify | App sin estado + volumen de descargas | No |
| Evolution API (WhatsApp Bridge) | orquestación | `2.3.7` | `2.3.8` | `evoapicloud/evolution-api:latest` | Servicio Coolify | Estado (Postgres + Redis) | No |
| System packages (apt) | orquestación / inferencia / local | `106 / 29 / 12` actualizables; `0` de seguridad | Repos apt | `apt` + `unattended-upgrades` | Estado (SO) | **Sí** (solo seguridad) | No |

### Hallazgos que condicionan el diseño

1. **Coolify es la única excepción de autoactualización entre los servicios de estado.**
   `instance_settings` declara `is_auto_update_enabled = true` y
   `auto_update_frequency = 21 0 * * *`. La política de servicios de estado exige tag fijado,
   backup verificado y OK del operador; el auto-update de Coolify se salta esa compuerta.
   Se declara como excepción en T-268 y se propone desactivarlo en una tarea posterior, no en
   este sprint.
2. **Tags flotantes generalizados.** n8n usa `next`; Ghost `6-alpine`; SearXNG no lleva tag;
   homepage, Calibre, Evolution, OmniRoute, FreeLLMAPI, Ollama y Qdrant usan `latest`;
   Open-WebUI usa `main`; Glances `latest-full`. Un `docker pull` o un redeploy de Coolify
   puede cambiar la versión sin que el adaptador lo autorice.
3. **Drift en n8n.** La imagen en ejecución es `docker.n8n.io/n8nio/n8n:next` (2.0.0), pero la
   definición de Coolify dice `latest`. El salto a 3.5.6 es de versión mayor y el canal `next`
   no es una base estable. Se clasifica como estado de alto riesgo; no se actualiza en la
   ronda 1.
4. **Infisical server: salto grande con migraciones de BD.** `v0.154.6 → v0.167.26`. El backup
   más reciente en R2 es del `2026-12-12T08:58:59Z`, 1.294.307 bytes; `pg_restore --list`
   devolvió `rc=0` y 1.706 entradas. Es la evidencia que habilita la ronda 1, pero no sustituye
   una restauración completa de ensayo.
5. **`infisical run` sin identidad no interactiva se cuelga.** Probado con `timeout 5`:
   `rc=124`. El adaptador y las tareas de inferencia deben usar una identidad de máquina
   (`INFISICAL_TOKEN`) o abortar a humano; nunca leer `.env` ni imprimir valores.
6. **System packages.** Los tres hosts tienen `unattended-upgrades` activo y cero
   actualizaciones de seguridad pendientes. Las actualizaciones no-security y los saltos de
   versión mayor son deliberados y requieren snapshot/backup.
7. **OpenCode y Orca quedan fuera de Sprint 52.** OpenCode `2.5.1` está al día; Orca
   `1.4.305 → 1.4.308` es autogestionado. La propuesta generada en el inbox se archiva como
   fuera de alcance al aprobar el sprint.

## Descubrimientos Scout (por tarea)

### T-268 — Inventario, clasificación y política por clase

- **Consultas Scout**: `docker image version inventory registry audit`,
  `docker pin image digest vs tag reproducible deployments`.
- **Resultado OSS**: no aparece una herramienta madura de inventario multi-host que cubra
  Docker + Coolify + apt + binarios locales con salida JSON y contrato de aprobación. Los
  paquetes npm detectados (`@pulumi/docker-build`, `cdk-ecr-deployment`, `dclint`) son de
  build/lint, no de inventario operativo.
- **Activo interno**: `scripts/agent/check-tooling-updates.sh` ya inspecciona cinco
  herramientas y genera propuestas en el inbox; `.agents/config/tooling-registry.yaml` ya
  declara el contrato de adaptadores.
- **Decisión**: **Desarrollo a medida justificado**. Extender el registro existente con
  entradas por herramienta y clases de actualización; no añadir una dependencia externa.

### T-269 — Adaptadores deterministas por clase

- **Consultas Scout**: `watchtower docker automatic container updates`,
  `docker compose pull pinned tag rollback`.
- **Resultado OSS**: Watchtower es la alternativa más conocida (24.5k⭐, Apache-2.0 en la
  prospección de esta sesión), pero autoactualiza sin tag fijado, sin backup verificado y sin
  compuerta de aprobación. `virtualzone/compose-updater` (81⭐, GPL-3.0) es más limitado.
  `mdschoff/updock` (3⭐, MIT) sí incorpora verificación de salud y rollback, pero es demasiado
  inmaduro para depender de él.
- **Decisión**: **Desarrollo a medida justificado**. Un CLI de adaptadores por clase
  (`coolify-service`, `docker-service`, `local-package`) con `--check`/`--apply`/`--json`,
  precondiciones, post-verificación y rollback. Se reutiliza el patrón de health/rollback de
  `updock` como idea, sin integrar la dependencia. Watchtower queda descartado.

### T-270 — Ronda 1: Infisical CLI + servidor

- **Consultas Scout**: `infisical self-hosted backup upgrade postgres`,
  `infisical self-hosted upgrade path sequential versions release notes v0.154 v0.167`.
- **Resultado OSS**: no hay un repositorio de backup/upgrade específico; el registro oficial
  es GitHub Releases de `Infisical/infisical` y el paquete npm `@infisical/cli` (`0.45.21`).
- **Activo interno**: `docs/idea-inbox/2026-12-12-infisical-update-adapter.md` ya define
  precondiciones (backup R2 ≤24 h, checksum, prueba de restauración), tag fijado,
  verificación posterior y rollback. Su contrato se absorbe en el adaptador de clase; no se
  crea un script per-tool.
- **Decisión**: **Reutilización de activo interno**. La ronda 1 usa el adaptador de clase
  `local-package` para el CLI y `coolify-service` para el servidor. Sin auto-update.

### T-271 — FreeLLMAPI, OmniRoute y OpenRouter

- **Consultas Scout**: `FreeLLMAPI import only free models OmniRoute provider`,
  `LLM gateway model catalog sync free models`.
- **Resultado OSS**: no hay una librería madura que haga el diff de catálogo y el reimporte
  free-only entre FreeLLMAPI y OmniRoute. `omniroute` (npm, v3.8.55) es el propio gateway,
  no una herramienta de sincronización. La documentación de la comunidad confirma el flujo
  de panel: «Import only free models».
- **Activo interno**: `scripts/ops/freellmapi-review.sh`, `scripts/ops/omniroute-review.sh`,
  `scripts/ops/inference-e2e.sh`, los runbooks y `.agents/tasks/task-265.md`.
- **Decisión**: **Desarrollo a medida justificado**. Diff determinista + reimporte free-only
  con verificación posterior. Si el reimporte es solo GUI, se documenta el paso exacto y se
  usa el panel con el operador; no se inventan endpoints en bucle.

### T-272 — Zhipu, Kiro y Groq

- **Consultas Scout**: `free LLM provider quota rate limit tracking`,
  `Kiro AWS agentic IDE API automation`.
- **Resultado OSS**: no hay una herramienta madura de seguimiento de cuotas multi-proveedor;
  `express-rate-limit` y `p-ratelimit` son middleware, no sondas de cuota. Para Kiro aparece
  `@magpie-community/opencode-kiro-auth` (0.1.56) y `agentic-coding-harness` (0.47.1), que
  confirman que el uso de suscripciones Kiro vía terceros existe, pero no son una API oficial.
- **Decisión**: **Desarrollo a medida justificado** para los probes de cuota con
  `inference-e2e.sh`. Kiro se evalúa en una propuesta separada, sin integración en este
  sprint. Groq se contrasta con cabeceras y panel oficial, no con blogs.

## Investigación Técnica y Fuentes

### T-268 — Inventario, clasificación y declaración en el registro

- **Query SearXNG**: `docker pin image digest vs tag reproducible deployments`
- **Enlaces reales devueltos**:
  - [Image digests — Docker Docs](https://docs.docker.com/dhi/explore/security-concepts/digests/)
  - [Pin a Docker base image by tag or digest: which keeps you patched? — Safeguard.sh](https://safeguard.sh/resources/blog/docker-base-image-tag-or-digest-which-patches-faster)
  - [Container Image Digests vs Tags: Why Pinning Matters — Safeguard.sh](https://safeguard.sh/resources/blog/container-image-digests-vs-tags-why-pinning-matters)
- **Query SearXNG**: `Coolify API list services update service docker image`
- **Enlaces reales devueltos**:
  - [List — Coolify Docs](https://coolify.io/docs/api/endpoints/applications/list-applications)
  - [Update — Coolify Docs](https://coolify.io/docs/api/endpoints/applications/update-application-by-uuid)
  - [Service application logs — Coolify Docs](https://coolify.io/docs/api/endpoints/service-applications/post-service-application-logs-by-service-and-app-uuid)
  - [coollabsio/coolify-cli — GitHub](https://github.com/coollabsio/coolify-cli)
- **Activos internos inspeccionados**:
  - `.agents/config/tooling-registry.yaml` (contrato actual: `adapter`, `version_source`,
    `registry`, `host_role`, `auto_execute: false`).
  - `scripts/agent/check-tooling-updates.sh` (sonda determinista con casos hardcodeados para
    OpenCode, Hermes, Orca, Infisical y Glances).
  - `scripts/ops/coolify.sh` (CLI de API para listar, inspeccionar, desplegar y actualizar
    compose).
- **Decisión técnica**: el registro se amplía con `update_class`
  (`coolify-service`, `docker-service`, `local-package`), `stateful`, `secret_bearing`,
  `self_updates`, `current_tag`, `target_policy` y `version_source`. Los hosts se referencian
  por `host_role`/`host_roles` resueltos contra `fleet.yaml`; nunca por hostname ni IP.
  `Coolify` se declara `self_updates: true` y `policy_exception: true`; no se desactiva en este
  sprint. La política se expresa una vez por clase, no por herramienta.

### T-269 — Adaptadores por clase y contrato determinista

- **Query SearXNG**: `watchtower docker automatic container updates`
- **Enlaces reales devueltos**:
  - [Watchtower: Automatic Updates for Docker Containers — Hacker News](https://news.ycombinator.com/item?id=10123905)
  - [containrrr/watchtower — GitHub](https://github.com/containrrr/watchtower)
  - [virtualzone/compose-updater — GitHub](https://github.com/virtualzone/compose-updater)
  - [mdschoff/updock — GitHub](https://github.com/mdschoff/updock)
- **Query SearXNG**: `docker compose pull pinned tag rollback`
- **Enlaces reales devueltos**:
  - [Image digests — Docker Docs](https://docs.docker.com/dhi/explore/security-concepts/digests/)
  - [Use specific image versions, never the latest tag — TechWorld with Nana](https://www.techworld-with-nana.com/post/top-8-docker-best-practices.html)
  - [Avoid Floating Tags & Pin Docker Base Images on VPS — CtrlOps](https://ctrlops.io/audit-fixes/docker/image-vulnerabilities/base-image-security)
- **Activos internos inspeccionados**:
  - `scripts/ops/coolify.sh` (autenticación Bearer, resolución dinámica de endpoint,
    redacción y `--json`).
  - `scripts/agent/check-tooling-updates.sh` (patrón de sonda, JSON y generación de inbox).
  - `scripts/agent/lib/cli-help.sh` (contrato de ayuda estándar).
  - `tests/validate-control-plane.sh` (suite no destructiva de referencia).
- **Decisión técnica**:
  - Un único `scripts/ops/stack-update.sh` con subcomandos de clase. No se crean scripts
    per-tool.
  - `--check` es solo lectura y devuelve JSON con `current`, `target`, `update_available`,
    `stateful`, `preconditions[]`, `risk` y `apply_allowed: false`. Exit `0` si la sonda
    completó; `20` si una precondición bloqueante impide aplicar.
  - `--apply` exige `--target <versión>` y `--confirm`; sin ambos, no toca nada. Exit `0`
    éxito, `30` fallo de aplicación, `40` fallo de post-verificación.
  - Precondiciones mínimas por clase:
    - `coolify-service`: servicio existe, tag actual coincide, salud actual OK, backup
      verificado ≤24 h para estado, tag destino existe, ventana de mantenimiento.
    - `docker-service`: contenedor y compose existen, imagen actual identificada, snapshot del
      volumen para estado, tag destino existe, salud actual OK.
    - `local-package`: paquete/binario instalado, versión actual y destino, espacio en disco,
      rollback a versión fijada.
  - Post-verificación: versión servida coincide, contenedor `healthy`, endpoint de salud 200,
    logs sin errores de migración, suite de control plane sin regresiones.
  - Rollback: se registra el tag/digest anterior y se ofrece `--rollback` con el mismo
    contrato; para estado, restaurar snapshot/volumen.
  - El checker `check-tooling-updates.sh` pasa a leer el registro para las entradas nuevas;
    no se duplica la lógica de versiones en dos sitios.

### T-270 — Infisical CLI y servidor: backup, tag fijado y verificación

- **Query SearXNG**: `Infisical self-hosted upgrade path sequential versions release notes v0.154 v0.167`
- **Enlaces reales devueltos**:
  - [Releases — Infisical/infisical — GitHub](https://github.com/Infisical/infisical/releases)
  - [Upgrade Infisical instance — Infisical Docs](https://infisical.com/docs/self-hosting/guides/upgrading-infisical)
  - [Infisical upgrade tool](https://upgrade.infisical.com/)
- **Query SearXNG**: `infisical self-hosted backup upgrade postgres`
- **Enlaces reales devueltos**:
  - [@infisical/cli — npm](https://www.npmjs.com/package/@infisical/cli)
- **Activos internos inspeccionados**:
  - `docs/idea-inbox/2026-12-12-infisical-update-adapter.md` (contrato de backup, tag fijado,
    Universal Auth, rollback).
  - Evidencia R2: dump de la BD de Infisical del `2026-12-12T08:58:59Z`, 1.294.307 bytes,
    SHA256 `1d9d683b670fd5e01477b702853624c5668a30344bb92e83dfda00647d4eeca5`;
    `pg_restore --list` `rc=0`, 1.706 entradas.
  - Estado del servicio: `/api/status` HTTP 200, contenedor `healthy`, imagen
    `infisical/infisical:v0.154.6`.
- **Decisión técnica**:
  - CLI: `local-package`, npm global, target `0.45.21`, rollback a `0.45.14`.
  - Servidor: `coolify-service`, target `v0.167.26`, tag fijado
    `infisical/infisical:v0.167.26`, backup ≤24 h verificado, ventana de mantenimiento,
    revisión previa con el upgrade tool de Infisical.
  - Verificación posterior: `/api/status` 200, contenedor `healthy`, migraciones sin error en
    logs, autenticación Universal Auth con `INFISICAL_TOKEN` (no interactiva) y lectura de una
    ruta de prueba sin volcar valores. Si no hay identidad de máquina, se aborta a humano.
  - Rollback: volver a `v0.154.6`; si la migración de BD lo exige, restaurar el dump verificado.

### T-271 — FreeLLMAPI free-only, OmniRoute y límite real de OpenRouter

- **Query SearXNG**: `FreeLLMAPI import only free models OmniRoute provider`
- **Enlaces reales devueltos**:
  - [Providers Guide — cheaper-inference/OmniRoute Wiki](https://github.com/cheaper-inference/OmniRoute/wiki/Providers-Guide)
  - [freellmapi gaps (audited vs v3.8.40) #5161 — OmniRoute](https://github.com/cheaper-inference/OmniRoute/issues/5161)
  - [freellmapi — Open Source Alternative to OpenRouter](https://www.opensourcealternatives.to/item/freellmapi)
- **Query SearXNG**: `OpenRouter GET api/v1/key credits free tier daily limit 1000`
- **Enlaces reales devueltos**:
  - [API Credit & Rate Limits — OpenRouter](https://openrouter.ai/docs/api_reference/limits)
  - [OpenRouter FAQ](https://openrouter.ai/docs/faq)
  - [OpenRouter rate limits: your free tier depends on what you've already paid — TrueFoundry](https://www.truefoundry.com/blog/openrouter-rate-limits-your-free-tier-depends-on-what-youve-already-paid)
- **Activos internos inspeccionados**:
  - `docs/runbooks/freellmapi-configuracion.md`: 42/108 proveedores, 220 modelos de chat,
    «Importar solo modelos gratuitos» pendiente; la importación actual trajo 337 modelos, la
    mayoría sin marca de gratis.
  - `docs/runbooks/omniroute-configuracion.md`: `gratuito` = Groq GPT OSS 120B → SambaNova
    DeepSeek-V3.2 → OpenRouter free → Kilo free → Mistral Small 4 → Kiro Sonnet 4.5 →
    NVIDIA Nemotron 3 Ultra → Ollama → WorkBuddy. FreeLLMAPI aún no está en combos.
  - `scripts/ops/freellmapi-review.sh` (lista `/v1/models`, probe `auto`, diff contra YAML).
  - `scripts/ops/inference-e2e.sh` (`--layer freellmapi`, `--tools`, `--json`).
  - `.agents/tasks/task-265.md` (T-265 ⚠️ Parcial: pendiente reimporte free-only y diff).
- **Decisión técnica**:
  - Ejecutar el inventario FreeLLMAPI (`/v1/models`, `auto` con `--tools`, búsqueda si
    `FREELLMAPI_SEARCH_URL` está definida) y el diff contra capa 1 y el YAML.
  - En OmniRoute, activar «Import only free models» y reimportar FreeLLMAPI; verificar el
    conteo y que no entren modelos sin marca de gratis. Si el reimporte es solo GUI, documentar
    el paso exacto y usar el panel con el operador; no inventar endpoints.
  - Snapshot del combo `gratuito` y del volumen `omniroute-data` antes de cambiar posiciones.
  - OpenRouter: `GET /api/v1/key` para leer `is_free_tier`, `limit`, `usage`,
    `limit_remaining` y `rate_limit.requests`; un probe free con `--tools` para capturar
    cabeceras `x-ratelimit-*`. Si `is_free_tier=false` y `rate_limit.requests=1000`, se
    documenta 1000 RPD; si no, se documenta 50 RPD y se ajusta el combo. Nunca se imprime la
    clave.
  - Cerrar T-265 solo con el diff, el reimporte free-only y la verificación de OpenRouter
    documentados; si falta cualquiera, T-265 sigue ⚠️.

### T-272 — Zhipu `glm-4.7-flash`, propuesta Kiro y revisión de Groq

- **Query SearXNG**: `site:docs.z.ai glm-4.7-flash`
- **Enlaces reales devueltos**:
  - [GLM-4.7 — Overview — Z.AI Developer Docs](https://docs.z.ai/guides/llm/glm-4.7)
  - [GLM-4.7-Flash — Cloudflare Workers AI](https://developers.cloudflare.com/ai/models/%40cf/zai-org/glm-4.7-flash/)
  - [Z.AI Pricing — GLM-4.7-Flash Free](https://docs.z.ai/guides/overview/pricing)
- **Query SearXNG**: `Kiro free tier limits terms of service API 2026`
- **Enlaces reales devueltos**:
  - [Pricing — Kiro](https://kiro.dev/pricing/)
  - [Billing — Kiro Docs](https://kiro.dev/docs/billing/)
- **Query SearXNG**: `Groq free tier rate limits 2026 tokens per day`
- **Enlaces reales devueltos**:
  - [Rate Limits — Groq Docs](https://console.groq.com/docs/rate-limits)
  - [Groq Free Tier Rate Limits 2026 — Klymentiev](https://klymentiev.com/blog/groq-pricing)
  - [Groq Free Tier Limits 2026 — Plugsky](https://plugsky.com/articles/free-groq-api-limits)
- **Activos internos inspeccionados**:
  - `.agents/config/inference-targets.yaml`: Zhipu usa `glm-4-flash` en
    `https://api.z.ai/api/paas/v4`.
  - `.agents/skills/inferencia-gratuita/SKILL.md`: posiciones de proveedores y criterio de
    «solo gratuitos verificados».
  - `docs/runbooks/omniroute-configuracion.md`: Groq GPT OSS 120B es primero en `gratuito` y
    `calidad`; Kiro está conectado por OAuth, marcado descontinuado y fuera de combos
    automáticos, pero funciona.
  - `scripts/ops/inference-e2e.sh` (`--tools`, `--max-tokens ≥256`, redacción).
- **Decisión técnica**:
  - Zhipu: verificar primero el ID real con `GET /models`; si `glm-4.7-flash` está disponible,
    actualizar `inference-targets.yaml` y ejecutar un probe `--tools` con un targets temporal
    de un solo proveedor. Si el ID no aparece, no se cambia el YAML y se documenta.
  - Kiro: propuesta en `docs/idea-inbox/` con evidencia de cuota (Free 50 créditos; Pro 1.000
    créditos/mes; trial de 500 créditos al primer upgrade) y ToS; no hay API pública
    documentada. Recomendación por defecto: mantener Kiro como proveedor OAuth manual, fuera
    de combos automáticos, y no integrar `opencode-kiro-auth` sin revisión de ToS.
  - Groq: la documentación oficial de Groq muestra para `openai/gpt-oss-120b` 30 RPM, 1.000
    RPD, 8.000 TPM y 200.000 TPD en el plan gratuito; el blog que anuncia 100 RPD no es fuente
    oficial. Se capturan cabeceras reales y el panel de límites; si el límite real baja, se
    desciende Groq en `gratuito` (no en `calidad` sin OK) y se prueba el combo con `--tools`.
    Snapshot del combo antes de cambiar y rollback si falla.

### Carril 2 (enmienda T-272) — Cambio de modelo principal de Hermes

- **Requisito (enmienda T-272)**: cambio de modelo principal en VPS. **Nemotron 3 Ultra**
  como principal; fallbacks **Gemini 3.5 Flash Lite**, **FreeLLMAPI auto** y **qwen2.5:3b**.
  Backup y verificación previa. **Kiro fuera de la ruta principal**.
- **Query SearXNG**: `Nemotron 3 Ultra Hermes configuration fallback chain`
- **Enlaces reales devueltos**: none (modelos Hermes se configuran vía panel de Orion/Orca)
- **Activos internos inspeccionados**:
  - `.agents/skills/inferencia-gratuita/SKILL.md`: posiciones actuales de proveedores.
  - `docs/runbooks/omniroute-configuracion.md`: Groq GPT OSS 120B es primero en `gratuito` y
    `calidad`; Kiro está conectado por OAuth, marcado descontinuado y fuera de combos
    automáticos, pero funciona.
  - `.agents/config/inference-targets.yaml`: Zhipu usa `glm-4-flash` en
    `https://api.z.ai/api/paas/v4`.
  - `scripts/ops/inference-e2e.sh` (`--tools`, `--max-tokens ≥256`, redacción).
- **Decisión técnica**:
  - Snapshot de la configuración actual de Hermes en el VPS.
  - Cambiar orden: Nemotron 3 Ultra primero, luego Gemini 3.5 Flash Lite, FreeLLMAPI auto,
    qwen2.5:3b.
  - Kiro fuera de la ruta principal (mantener conexión pero no incluir en combos automáticos).
  - Verificación posterior: probe `--layer omniroute --tools` con cada modelo en la nueva
    secuencia; confirmar salud del gateway; logs sin errores de fallback.
  - Rollback: restaurar snapshot y probar con los mismos probes.
