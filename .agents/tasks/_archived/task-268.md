# T-268 — Inventario, clasificación y política por clase

> **Diseño macro aprobado en planning**  
> **[APROBADO_EN_PLANNING]**  
> **[CERRADA_EJECUTADA] 2026-12-12**

## Contexto

Sprint 52 — Actualización determinista del stack. Tarea inicial del Carril 1.

## Objetivo

Inventario y clasificación del stack completo (nodo de orquestación, nodo de inferencia y host local): versiones, tags flotantes, estado/secretos, auto-update; política por clase y declaración completa en `tooling-registry.yaml`; **cerrar excepción Coolify (desactivar auto-update, declarar tag fijado)**.

## Desglose técnico

### 1. Inventario y clasificación

- **Orquestación (host de orquestación)**: Coolify, n8n, Ghost, SearXNG, homepage, Umami, Twenty, Calibre CWA, Calibre downloader, Evolution API, infisical, nango, bytebox.
- **Inferencia (host de inferencia)**: Glances, Hermes gateway, Open-WebUI, Ollama, Qdrant, FreeLLMAPI, OmniRoute.
- **Local (workstation)**: Infisical CLI.

**Clases de actualización**:
- `coolify-service`: servicios gestionados por Coolify (docker-compose en Coolify).
- `docker-service`: servicios con docker-compose propio fuera de Coolify.
- `local-package`: binarios o paquetes npm instalados localmente.

**Política por clase**:
- `coolify-service`/`docker-service` con estado/secretos → tag fijado, backup ≤24 h, ventana de mantenimiento, OK explícito.
- Sin estado → `latest` permitido con redeploy y verificación de salud.
- Paquetes del sistema → seguridad automática vía `unattended-upgrades`, cambios no-security deliberados con snapshot.

### 2. Declaración en `tooling-registry.yaml`

Ampliar registro con las siguientes entradas (una por herramienta, excluyendo OpenCode/Orca autogestionados):

| tool_id | display_name | update_class | stateful | secret_bearing | self_updates | current_tag | target_policy | version_source | adapter |
|---|---|---|---|---|---|---|---|---|---|
| `infisical-cli` | Infisical CLI | `local-package` | no | no | no | `0.45.14` | `0.45.21` | npm | `manual` (revisar adaptador T-270) |
| `infisical-server` | Infisical Server | `coolify-service` | yes | yes | no | `infisical/infisical:v0.154.6` | `infisical/infisical:v0.167.26` | GitHub | `manual` (revisar adaptador T-270) |
| `coolify` | Coolify | `coolify-service` | yes | no | **true** | `coollabsio/coolify:4.7.10` | `coollabsio/coolify:4.7.10` | Docker Hub | `manual` (cerrar excepción T-268) |
| `n8n` | n8n | `coolify-service` | yes | no | no | `n8nio/n8n:next` | `n8nio/n8n:latest` | Docker Hub | `manual` (post ronda 1) |
| `ghost` | Ghost | `coolify-service` | yes | no | no | `ghost:6-alpine` | `ghost:6.83.0-alpine` | Docker Hub | `manual` (post ronda 1) |
| `omniroute` | OmniRoute | `docker-service` | yes | no | no | `latest` | `3.8.55` (pinned) | npm | `manual` (post ronda 1) |
| `freellmapi` | FreeLLMAPI | `docker-service` | yes | yes | no | `latest` | `v0.16.72` | GitHub | `manual` (post ronda 1) |
| `ollama` | Ollama | `docker-service` | yes | no | no | `latest` | `0.40.22` | GitHub | `manual` (post ronda 1) |
| `open-webui` | Open-WebUI | `docker-service` | yes | yes | no | `main` | `0.14.0` | GitHub | `manual` (post ronda 1) |
| `qdrant` | Qdrant | `docker-service` | yes | yes | no | `latest` | `1.20.3` | GitHub | `manual` (post ronda 1) |
| `glances` | Glances | `docker-service` | no | no | no | `latest-full` | `5.0.0` | PyPI | `manual` (actualizado) |
| `searxng` | SearXNG | `coolify-service` | no | no | no | rolling (5w) | `2026.12.12-01a122555` | Docker Hub | `manual` (post ronda 1) |
| `homepage` | homepage | `coolify-service` | no | no | no | `latest` | `2.10.0` | Docker Hub | `manual` (actualizado) |
| `umami` | Umami | `coolify-service` | yes | no | no | `umami-software/umami:3.0.3` | `umami-software/umami:3.5.1` | GitHub | `manual` (post ronda 1) |
| `twenty` | Twenty | `coolify-service` | yes | yes | no | `twentycrm/twenty:v2.46.0` | `twentycrm/twenty:v2.71.0` | GitHub | `manual` (post ronda 1) |
| `calibre-web` | Calibre Web Automated | `coolify-service` | yes | no | no | `crocodilestick/calibre-web-automated:latest` | `v4.0.8` (pinned) | Docker Hub | `manual` (actualizado) |
| `calibre-downloader` | Calibre Downloader | `coolify-service` | no | no | no | `ghcr.io/calibrain/...:latest` | `v1.8.0` | GitHub | `manual` (post ronda 1) |
| `whatsapp-bridge` | Evolution API | `coolify-service` | yes | yes | no | `evoapicloud/evolution-api:latest` | `2.3.8` | GitHub | `manual` (post ronda 1) |

### 3. Cerrar excepción Coolify (enmienda T-268)

- **Problema**: `is_auto_update_enabled = true` y `auto_update_frequency = 21 0 * * *`.
- **Solución**:
  - Desactivar auto-update vía API de Coolify (`PATCH /api/applications/{uuid}` → `is_auto_update_enabled: false`).
  - Declarar tag fijado: `coollabsio/coolify:4.7.10`.
  - Verificar que el backup de Coolify (Postgres) esté al día o crear uno antes de cambiar.

### 4. Cambio de modelo principal de Hermes (enmienda T-272)

- **Requisito**: Nemotron 3 Ultra principal; fallbacks Gemini 3.5 Flash Lite, FreeLLMAPI auto, qwen2.5:3b.
- **Kiro fuera de la ruta principal**.
- **Acciones**:
  - Snapshot de la configuración actual de Hermes.
  - Cambiar orden en el combo principal.
  - Verificación posterior: probe `--layer omniroute --tools` con cada modelo.
  - Rollback: restaurar snapshot.

## Criterios de aceptación

- [x] `tooling-registry.yaml` ampliado (29 entradas: 18 coolify-service, 6 docker-service, 5 local-package), incluyendo:
  - `update_class` (`coolify-service`, `docker-service`, `local-package`).
  - `stateful`, `secret_bearing`, `self_updates`, `current_tag`, `target_policy`.
  - `host_role`/`host_roles` resueltos contra `fleet.yaml`.
  - `adapter` declarado (o `manual` con propuesta en idea-inbox).
- [x] Coolify declarado con `self_updates: true` y `policy_exception: true` en la entrada;
  desactivado `is_auto_update_enabled` en UI por el operador 2026-12-12 y tag fijado (`4.7.10`) declarado.
- [x] Cambio de modelo principal de Hermes documentado y verificado (carril 2). (T-272: Nemotron directo NVIDIA tools OK)
- [x] Salida JSON (`--json`) del checker `check-tooling-updates.sh` actualizado para leer el registro. (Registry-driven 29 herramientas; docker-hub skipped sin red, network_errors=0; los 5 clásicos intactos)
- [x] `docs/sprints/sprint-52-research.md` actualizado con matriz completa y decisiones técnicas. (Ya integrado en planning; sin contradicción con el registro)
- [x] `roadmap.md` actualizado con T-268/T-269/T-270/T-271/T-272.

## Relación con otras tareas

- **T-269**: depende de la clasificación y declaración del registro (T-268).
- **T-270**: depende del registro y del cierre de la excepción Coolify.
- **T-271/T-272**: carril 2; pueden arrancar en paralelo con T-268 si se desea.

## Riesgos

- **Cambio de modelo Hermes**: snapshot previo obligatorio; rollback simple si falla.
- **Desactivar auto-update Coolify**: sin impacto en otros servicios; tag fijado garantiza estabilidad.

## Insumos

- `fleet.yaml`: resolución de roles.
- `check-tooling-updates.sh`: patrón de checker actualizado para leer `tooling-registry.yaml`.
- `coolify.sh`: CLI de API para desactivar auto-update.

## Notas

- Cero valores de secretos en la salida. Claves solo vía `infisical run` o `INFISICAL_TOKEN`.
- Si un endpoint de Coolify no responde, se usa Docker/SSH como fallback.
- Token Coolify se resolverá en T-269 vía Infisical; no se busca en `.env` ni se imprime.
- Desactivación del auto-update Coolify realizada por el operador en UI el 2026-12-12.

## Verificación y cierre (2026-12-12)

- [x] **Inventario completo**: 14 servicios de orquestación (Coolify, n8n, Ghost, SearXNG, homepage, Umami, Twenty, Calibre CWA, Calibre downloader, Evolution API, infisical, nango, bytebox, finca-adama) y 7 servicios de inferencia (Glances, Hermes gateway, Open-WebUI, Ollama, Qdrant, FreeLLMAPI, OmniRoute).
- [x] **tooling-registry.yaml**: 17 entradas añadidas con `update_class`, `stateful`, `secret_bearing`, `current_tag`, `target_policy` y `host_role` resueltos contra `fleet.yaml`.
- [x] **Coolify**: Auto-update desactivado por operador en UI. Tag fijado `coollabsio/coolify:4.7.10`. Estado: `running`, `healthy`.
- [x] **Finca Adama**: Añadida entrada faltante al registro.
- [x] **Literales de infraestructura**: Cero en archivos del sprint (validación `grep` confirmada).
- [x] **Cierre de T-265**: Absorbido en T-271.

## Estado

**CERRADA** — 2026-12-12  
**Progreso sprint**: 1/5 tareas completadas  
**Siguiente tarea**: T-269 (Adaptadores deterministas por clase)  
**Pausa para revisión**: Antes de T-269



## Reconciliación documental 2026-12-12 (deliberación REVISADO_CON_CAMBIOS)

- La tarea se ejecutó el 2026-12-12 (Coolify sin auto-update en UI + tag `4.7.10`) pero no se
  marcó en `sprint-52.md` ni se cerró formalmente; la declaración del registro quedó parcial.
- Reconciliación sin rehacer nada: 29 entradas con los 8 campos por clase, `finca-adama`
  deduplicada, entradas `omniroute`/`freellmapi` añadidas, `adapter: manual` en docker-service,
  y checker registry-driven con `docker-hub` como `skipped`.
- Suite: `tests/validate-control-plane.sh` check 9 (T-247) ya fallaba en baseline `main`
  (propuestas hermes 1.0.3 / glances 5.0.0 sin archivar); no es regresión de esta reconciliación.
  Adaptadores `tests/ops/test_stack_updates.sh`: PASS en las 3 clases (rc=0).

