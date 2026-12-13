# Sprint 52 — 2026-12-14 → 2026-12-18

## Estado
🟡 En curso

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| T-268 | Inventario y clasificación del stack en el nodo de orquestación, nodo de inferencia y host local: versiones, tags flotantes, estado/secretos, auto-update; política por clase y declaración completa en `tooling-registry.yaml`; **cerrar excepción Coolify (desactivar auto-update, declarar tag fijado)** | M | ✅ Hecho — ejecutada 2026-12-12 (Coolify sin auto-update UI, tag 4.7.10 fijado); reconciliación documental y cierre formal 2026-12-12 | — | `.agents/tasks/task-268.md` |
| T-269 | Adaptadores deterministas por clase (`coolify-service`, `docker-service`, `local-package`) con `--check`/`--apply`/`--json`, precondiciones, post-verificación y rollback; checker registry-driven | L | ✅ Hecho — adaptadores por clase + tests 7/7 ejecutados 2026-12-12; reconciliación y cierre formal 2026-12-12 (checker registry-driven, docker-hub skipped) | T-268 | `.agents/tasks/task-269.md` |
| T-270 | Ronda 1: Infisical CLI `0.45.14 → 0.45.21` y servidor `v0.154.6 → v0.167.26` con backup R2 ≤24 h verificado, tag fijado, **verificar tablas en esquema public (migration username-merge)** y health checks | M | ✅ Completada — CLI 0.45.21, servidor v0.167.26 tag fijado, `/api/status` 200, identidad post-upgrade OK, copia fresca verificada, esquema `public` 216 tablas. Incidente intermedio resuelto por rollback (volumen duplicado por API) sin restaurar dump y re-apply solo-tag. | T-269 | `.agents/tasks/task-270.md` |
| T-271 | Cerrar T-265: FreeLLMAPI `/v1/models` + `auto` + búsqueda, reimporte solo gratuitos en OmniRoute y verificación del límite real de OpenRouter por headers | M | ✅ Hecho | — | `.agents/tasks/task-271.md` |
| T-272 | **Carril 2: registro resultado Nemotron directo NVIDIA (cambio Hermes ya ejecutado 2026-12-12)**; Zhipu `glm-4.7-flash` con probe `--tools`; propuesta Kiro con cuota/ToS (Kiro sigue 1º en «calidad», decisión pendiente operador); revisión de Groq en `gratuito` con backup del panel | M | ✅ Hecho | T-271 | `.agents/tasks/task-272.md` |
| T-273 | Capa «declared» inference-matrix: leer modelos de `~/.config/opencode/opencode.jsonc`, probe texto + `--tools echo(valor=42)` x3 secuencial con pausa, clasificar ok/cooldown/429/error/no-tool-call, salida JSON + tabla Markdown; cero secretos | S | ✅ Hecho — adaptador `scripts/ops/inference-matrix-declared.sh` + tests 16/16 (2026-12-14); referenciada en skill `inferencia-gratuita` | — | `docs/idea-inbox/2026-12-12-inference-matrix-declared.md` |
| T-279 | Sonda read-only de servicios desplegados (SSH + Coolify): inventario real, cruce con `tooling-registry.yaml`, comparación tag/digest contra upstream, auto-gestión y built local; `check-tooling-updates.sh` la usa por defecto y conserva `--local` + dedup offline con fixture | M | [APROBADO_EN_PLANNING] | — | `.agents/tasks/task-279.md` |

## Régimen Operativo del Sprint
> Se sella en la primera sesión de /session-start tras consulta proactiva única al operador.
- **Régimen**: Tarea a tarea (Clásico) — **aprobado en planning 2026-12-12**
- **Orden de Carriles (DAG de dependencias)**:
  - Carril 1 (registro, adaptadores y ronda 1): `T-268 → T-269 → T-270`
  - Carril 2 (inferencia + Hermes): `T-271 → T-272`
- **Sellado en**: 2026-12-12

## Notas de planning

- **Origen**: Sprint 51 cerrado con 4/5 tareas; T-265 queda ⚠️ Parcial (reimporte FreeLLMAPI
  con solo gratuitos y diff de inventario). Se absorbe en T-271 en lugar de crear una sexta
  tarea; T-265 no se cierra hasta que T-271 aporte la evidencia completa.

---

### ✅ **CAMBIO YA EJECUTADO — T-272 (Carril 2, enmienda)**

**Fecha**: 2026-12-12  
**Estado**: Completado y verificado (actualizado 2026-12-12)

**Cambio realizado en VPS (host de inferencia)**:
- **Modelo principal**: `nvidia/nvidia/nemotron-3-ultra-550b-a55b` (NVIDIA Nemotron 3 Ultra directo vía NVIDIA NIM en OmniRoute, **contexto declarado 1,000,000** — nativo del modelo, el catálogo OmniRoute no lo expone)
- **Fallbacks en orden** (intactos):
  1. `freellmapi/gemini-3.5-flash-lite` vía OmniRoute (contexto 800K)
  2. `auto` vía FreeLLMAPI (contexto 1M)
  3. `qwen2.5:3b` vía Ollama local
- **Eliminado**: `gemini-3.5-flash` (20 RPD) de la cadena de fallbacks
- **Kiro**: Fuera de la ruta principal (mantiene conexión OAuth pero no en combos automáticos)

**Verificaciones**:
- ✅ Backup previo: `~/.hermes/config.yaml.backup-20261212-113834` (chmod 600)
- ✅ Gateway OmniRoute activo y sirviendo 1813 modelos
- ✅ Modelo `nvidia/nvidia/nemotron-3-ultra-550b-a55b` registrado en catálogo (owned_by: nvidia)
- ✅ One-shot real de Hermes respondiendo con el modelo principal **sin fallback** (verificado en logs)
- ✅ Tool calling válida (terminal `date -u` ejecutado correctamente)
- ✅ Latencia ~7s con tool call (comparable a versión FreeLLMAPI)

**Rollback probado**: Backup disponible y funcional (`~/.hermes/config.yaml.backup-20261212-104733` y `~/.hermes/config.yaml.backup-20261212-113834`).

---

### 📊 **PRUEBA Y CAMBIO A MODELO DIRECTO NVIDIA (2026-12-12)**

**Antecedentes**: Prueba inicial comparó `freellmapi/nemotron-3-ultra-550b` (contexto 800K catálogo) vs `nvidia/nvidia/nemotron-3-ultra-550b-a55b` (contexto N/A catálogo). Decisión inicial: no cambiar por falta de contexto en catálogo.

**Cambio de criterio**: El modelo Nemotron 3 Ultra 550B **tiene contexto nativo de 1,000,000 tokens** (especificación NVIDIA). El catálogo OmniRoute no lo expone por limitación del proveedor `nvidia`, no por limitación del modelo. Se declara manualmente en Hermes (`limit.context: 1000000`) sincronizado con la especificación técnica real.

**Decisión final**: **SE CAMBIA** el modelo principal al directo de NVIDIA.
- Tool calling funciona igual (terminal verificado)
- Latencia equivalente (~7-8s vs ~11s, dentro de variabilidad)
- Contexto real 1M > 800K anterior
- Evita capa intermedia FreeLLMAPI (menos saltos, mejor control)

**Fallbacks intactos**: Flash Lite, FreeLLMAPI auto, qwen2.5:3b (sin cambios).
- **Alcance**: inventario y actualización determinista de Infisical (CLI + servidor), Coolify,
  n8n, Ghost, OmniRoute, FreeLLMAPI, Ollama, Open-WebUI, Qdrant, Glances, SearXNG, homepage,
  Umami, Twenty, Calibre (CWA + downloader), WhatsApp Bridge (Evolution API) y paquetes del
  sistema. OpenCode y Orca son autogestionados y quedan **fuera** de Sprint 52; la propuesta
  de Orca `1.4.305 → 1.4.308` se archiva como fuera de alcance al aprobar.
- **Evidencia de inventario**: matriz completa y probes en
  `docs/sprints/sprint-52-research.md`. Resumen: Coolify `4.7.10` es la única excepción de
  auto-update (`is_auto_update_enabled=true`, `21 0 * * *`); n8n está en `next` (2.0.0) con
  salto mayor a 3.5.6; Ghost `6-alpine` 6.79.0 → 6.83.0; Infisical server `v0.154.6` →
  `v0.167.26`; Ollama 0.31.2 → 0.40.22; Qdrant 1.18.2 → 1.20.3; Open-WebUI 0.10.2 → 0.14.0;
  Glances 4.5.9 → 5.0.0; Twenty v2.46.0 → v2.70.0/v2.71.0; Umami 3.0.3 → 3.5.1;
  Evolution 2.3.7 → 2.3.8; FreeLLMAPI v0.16.71 → v0.16.72. SearXNG, homepage, OmniRoute y
  Calibre CWA ya están en su última versión; el downloader de Calibre no expone versión.
- **Política por clase**: servicios de estado o con secretos → tag fijado, backup verificado
  ≤24 h, ventana de mantenimiento y OK explícito del operador por servicio; servicios sin
  estado → `latest` permitido con redeploy y verificación de salud; paquetes del sistema →
  seguridad automática vía `unattended-upgrades`, cambios no-security y saltos mayores
  deliberados con snapshot. `auto_execute` sigue en `false` en el registro.
- **Ronda 1**: solo Infisical CLI y servidor. El backup de Infisical en R2 del
  `2026-12-12T08:58:59Z` (1.294.307 bytes, `pg_restore --list` `rc=0`, 1.706 entradas) habilita
  la precondición; antes del cambio de tag se vuelve a verificar antigüedad ≤24 h y se verifica
  que las tablas están en el esquema `public` de PostgreSQL (migration `username-merge` falla si
  no). El resto del stack se actualiza en rondas posteriores tras validar el contrato de
  adaptadores.
- **Enmienda T-268**: cerrar excepción Coolify. Desactivar `is_auto_update_enabled` y declarar
  tag fijado (`coollabsio/coolify:4.7.10`); no se usa auto-update interno. Ejecutado en T-268.
- **Enmienda T-270**: Infisical. Changelog revisado por Chispa. Salto directo `v0.154.6 → v0.167.26`
  soportado, migraciones automáticas al arrancar. Breaking solo en agent-vault v0.166.6, que no
  usamos. **Precondiciones**: verificar tablas en esquema `public` (migration `username-merge`
  falla si no); copia R2 ≤24 h restaurable. **Rollback**: restaurar copia + tag anterior, nunca
  bajar tag contra base migrada. **Verificación posterior**: probar `infisical run` con la
  identidad habitual, no solo el panel.
- **Enmienda T-272**: cambio modelo principal de Hermes en VPS. **Nemotron 3 Ultra** principal;
  fallbacks **Gemini 3.5 Flash Lite**, **FreeLLMAPI auto** y **qwen2.5:3b**. Backup y verificación
  previa. **Kiro fuera de la ruta principal**. Incluido en T-272 (carril 2).
- **Adaptadores**: un CLI por clase, no un script por herramienta. Watchtower se descarta
  porque autoactualiza sin tag fijado, backup verificado ni compuerta de aprobación; no se
  añade dependencia externa. El contrato `--check`/`--apply`/`--json` incluye precondiciones,
  post-verificación y rollback. Los adaptadores viven en `scripts/ops/` del core y se invocan
  desde los satélites; el núcleo no incorpora lógica específica de host. Hermes ya tiene un
  adaptador parcial declarado (`adapter_contract: partial`); su adaptación completa queda
  fuera de este sprint.
- **Gobernanza y secretos**: claves solo vía `infisical run` o `INFISICAL_TOKEN`; cero valores
  en informes, commits o chat. Los PRs se abren en borrador y no se mergean sin aprobación
  explícita. Las actualizaciones de estado exigen OK por servicio, no una autorización global.
- **Riesgos**: n8n `next` 2.0.0 → 3.5.6 es un salto mayor de estado; Infisical server exige
  revisar migraciones de BD y probar rollback; el reimporte free-only de OmniRoute puede ser
  solo GUI; `infisical run` sin identidad no interactiva se cuelga (`timeout 5`, `rc=124`), así
  que T-270/T-271 usan `INFISICAL_TOKEN` o abortan a humano; la cuota de Groq se contrasta con
  cabeceras y panel oficial, no con blogs.
- **Carril 2 (enmienda T-272)**: cambio de modelo principal de Hermes en el VPS.
  **Nemotron 3 Ultra** como principal; fallbacks **Gemini 3.5 Flash Lite**, **FreeLLMAPI auto**
  y **qwen2.5:3b**. Backup y verificación previa. **Kiro fuera de la ruta principal**.
- **Cierre de inferencia**: T-271 cierra T-265 y verifica OpenRouter (`is_free_tier`,
  `rate_limit.requests`, cabeceras `x-ratelimit-*`); T-272 actualiza Zhipu, propone Kiro con
  cuota/ToS, revisa la posición de Groq en `gratuito` con snapshot del combo y rollback,
  **y ejecuta el cambio de modelos de Hermes**.
- **Límite de tamaño**: una sola tarea L (T-269); el resto M. No se ejecuta ninguna
  actualización durante el planning.
- **Pendiente de aprobación**: este archivo queda en borrador. Al recibir `APROBADO` se sellan
  los task files T-268..T-272 con `## Diseño macro aprobado en planning` y
  `[APROBADO_EN_PLANNING]`, se actualiza `roadmap.md`, se archivan los inbox procesados y se
  fija el régimen en la primera sesión de `/session-start`.

## Diseño macro aprobado en planning
- **Régimen**: Tarea a tarea (Clásico) — **aprobado en planning 2026-12-12**
- **Enmiendas aprobadas**:
  1. T-268: cerrar excepción Coolify (desactivar auto-update, declarar tag fijado).
  2. T-270: Infisical con migraciones automáticas, verificar tablas en `public`, backup R2 ≤24 h.
  3. T-272: cambio modelo principal de Hermes (Nemotron 3 Ultra, fallbacks Gemini 3.5 Flash Lite, FreeLLMAPI auto, qwen2.5:3b, Kiro fuera de ruta).
- **Sellado en**: 2026-12-12

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| T-268 | Inventario y clasificación del stack en el nodo de orquestación, nodo de inferencia y host local: versiones, tags flotantes, estado/secretos, auto-update; política por clase y declaración completa en `tooling-registry.yaml`; **cerrar excepción Coolify (desactivar auto-update, declarar tag fijado)** | M | ✅ Hecho — ver tabla de estado vigente | — | `.agents/tasks/task-268.md` |
| T-269 | Adaptadores deterministas por clase (`coolify-service`, `docker-service`, `local-package`) con `--check`/`--apply`/`--json`, precondiciones, post-verificación y rollback; checker registry-driven | L | ✅ Hecho — ver tabla de estado vigente | T-268 | `.agents/tasks/task-269.md` |
| T-270 | Ronda 1: Infisical CLI `0.45.14 → 0.45.21` y servidor `v0.154.6 → v0.167.26` con backup R2 ≤24 h verificado, tag fijado, **verificar tablas en esquema public (migration username-merge)** y health checks | M | ✅ Completada — ver tabla de estado vigente | T-269 | `.agents/tasks/task-270.md` |
| T-271 | Cerrar T-265: FreeLLMAPI `/v1/models` + `auto` + búsqueda, reimporte solo gratuitos en OmniRoute y verificación del límite real de OpenRouter por headers | M | ✅ Hecho — ver tabla de estado vigente | — | `.agents/tasks/task-271.md` |
| T-272 | **Carril 2: cambio modelo Hermes principal en VPS — Nemotron 3 Ultra principal, fallbacks Gemini 3.5 Flash Lite, FreeLLMAPI auto y qwen2.5:3b, con backup y verificación; Kiro fuera de ruta principal**; Zhipu `glm-4.7-flash` con probe `--tools`; propuesta Kiro con cuota/ToS; revisión de Groq en `gratuito` con backup del panel | M | ✅ Hecho — ver tabla de estado vigente | T-271 | `.agents/tasks/task-272.md` |
