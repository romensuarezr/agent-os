# Roadmap — agent-os

## En curso
- **Sprint 55**: Endurecimiento del Core — Compuertas, CI, Auditoría y Delegación (T-285 a T-293). 🟡 En curso. Ver `docs/sprints/sprint-55.md`. Régimen Desatendido A aprobado por el operador 2026-12-15; fuente: auditoría de puntos ciegos nº 2 (Issue #52). Carril 1: T-285 → T-286 → T-287 → T-288 → T-289; Carril 2: T-290 → T-291 → T-292 → T-293. Sin despliegue a satélites hasta cerrar el sprint.
  - [T-285] Delegación vía arnés `opencode-dispatch.sh` con modelo del inventario (`tool_ok` ≤7d ∧ fuera de denylist); subagente de sesión fuera de la vía; modo `direct` solo tras parada a humano con autorización registrada; sin modelo `tool_ok` → fail-closed, sin fallback (M). ⬜ Pendiente.
  - [T-286] Una sola ruta a main: `worktree-merge.sh` y `promote-to-main.sh` con `merge-conditional.sh` ligado por SHA (`headRefOid == HEAD`), sin bypasses en staging-gate y `--dry-run` real (L). ⬜ Pendiente.
  - [T-287] Revisor y cierre no autoaprobables: `--mock` y overrides solo en test-mode registrado; `close-task.sh` con verificación previa de juez, sin `git add -A` ciego y `SIN_REVISOR` bloqueante (M). ⬜ Pendiente.
  - [T-288] Juez desacoplado desde la base protegida (`origin/main`) y `--strict` real en `verify-goal.sh` (rechazo de omisiones, diff vacío = FAIL, escáner ausente = FAIL) (M). ⬜ Pendiente.
  - [T-289] Registro obligatorio de bypasses en `bypass-ledger.jsonl`, despacho con sprint obligatorio y `rm -rf` acotado exclusivamente a subdirectorios de `.worktrees/` (M). ⬜ Pendiente.
  - [T-290] Runner Python con conteo de tests >0 e inventario único de suites; corregir `test_web_compliance_geo.py` sin punto de entrada (S). ⬜ Pendiente.
  - [T-291] Escáner de seguridad con redacción estricta (`lib/redact.sh`), detección de secretos sin exenciones ciegas de prefijo e ignores estructurados con motivo y caducidad (M). ⬜ Pendiente.
  - [T-292] Sincronización honesta: `sync.sh` con exit parcial honesto, ledger no adelantado falsamente y backup preventivo de configuraciones locales (M). ⬜ Pendiente.
  - [T-293] Release determinista: rango validado contra tags anteriores, deduplicación de notas de commit y `gh release create` ligado obligatoriamente a `--target <SHA>` de origin/main (M). ⬜ Pendiente.

## Próximo
- **Sprint 52**: Actualización determinista del stack (T-268 a T-272). 🟡 En pausa. Ver `docs/sprints/sprint-52.md`. Régimen Tarea a tarea (Clásico) aprobado 2026-12-12; ejecución tras aprobación macro.
  - [T-268] Inventario y clasificación del stack; política por clase y declaración completa en `tooling-registry.yaml`; cerrar excepción Coolify (desactivar auto-update, tag fijado) (M). ⬜ Pendiente.
  - [T-269] Adaptadores deterministas por clase (`coolify-service`, `docker-service`, `local-package`) con `--check`/`--apply`/`--json`, precondiciones, post-verificación y rollback; checker registry-driven (L). ⬜ Pendiente.
  - [T-270] Ronda 1: Infisical CLI `0.45.14 → 0.45.21` y servidor `v0.154.6 → v0.167.26` con backup R2 ≤24 h verificado, tag fijado, verificar tablas en esquema public y health checks (M). ⬜ Pendiente.
  - [T-271] Cerrar T-265: FreeLLMAPI `/v1/models` + `auto` + búsqueda, reimporte solo gratuitos en OmniRoute y verificación del límite real de OpenRouter por headers (M). ⬜ Pendiente.
  - [T-272] Carril 2: cambio modelo Hermes principal en VPS — Nemotron 3 Ultra principal, fallbacks Gemini 3.5 Flash Lite, FreeLLMAPI auto y qwen2.5:3b, con backup y verificación; Kiro fuera de ruta principal; Zhipu `glm-4.7-flash` con probe `--tools`; propuesta Kiro con cuota/ToS; revisión de Groq en `gratuito` (M). ⬜ Pendiente.

## Próximo
- **Sprint 51**: Verificación E2E de la pila de inferencia gratuita (T-263 a T-267). 🟡 En curso. Ver `docs/sprints/sprint-51.md`. Régimen Desatendida sellado 2026-12-11; ejecución en worktree desde head del PR #5 (borrador, sin merge).
  - [T-263] Validar harness E2E (`inference-e2e.sh`) en dry-run, `max_tokens` ≥256, enmascarado y `inference-targets.yaml` sin secretos (M). ⬜ Pendiente.
  - [T-264] Capa 1: APIs directas, 1 modelo/proveedor con `--tools`; Ollama local modelo a modelo (L). ⬜ Pendiente.
  - [T-265] Capa 2: FreeLLMAPI `/v1/models`, `auto` y búsqueda; diff vs capa 1/YAML (M). ⚠️ Parcial (spillover absorbed en T-271).
  - [T-266] Capa 3: verificar por API cero Ollama en combos de producción; fallback forzado solo en combo efímero con reversión (M). ⬜ Pendiente.
  - [T-267] Capa 4: Hermes/OpenCode contra combos; probe `ollama/qwen2.5:3b`, skill e informe E2E consolidado en PR #5 borrador (M). ⬜ Pendiente.

## Próximo
- **Sprint 47**: Tooling Homologation, Generación Automática del Manifest de Assets, ByteBox Curator y Promoción a Main (T-248 a T-251). Formalizado como release `v1.43.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-47.md`.
- **Sprint 46**: Paralelismo Operativo `C=2`, Remediación del Revisor Adversarial, Auditoría Dinámica UI y Sandbox de Workers (T-243 a T-247). Formalizado como release `v1.42.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-46.md`.
- **Sprint 45**: Revisor Hydrogen, Seguridad UI Pública, Calibración de Paralelismo y Hardening del Harness (T-238 a T-242). Formalizado como release `v1.41.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-45.md`.
- **Sprint 44**: Integración Nativa con Orca 1.4.268, Gobernanza de Bots y Actualización del Stack de Flota (T-233 a T-237). Formalizado como release `v1.40.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-44.md`.
- **Sprint 43**: Dashboard Homepage Operativo, Stack Completo Coolify y Telemetría Multi-Host Glances DataManager (T-228 a T-232). Formalizado como release `v1.39.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-43.md`.
- **Sprint 42**: Hermes VPS Autonomía Proactiva, Auto-Sincronización del Core, Recarga en Caliente de Skills y Contratos Operativos (T-224 a T-227). Formalizado como release `v1.38.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-42.md`.
- **Sprint 41**: Orquestación, Sincronización Bidireccional Core-Satélites y Universalización de Despliegues Coolify (T-219 a T-223). Formalizado como release `v1.37.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-41.md`.
- **Sprint 40**: Hermes Conserje (WhatsApp/Telegram), Harness Antigravity Dual Google Pro y Observabilidad Proactiva de Flota (T-214 a T-218). Formalizado como release `v1.36.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-40.md`.
- **Sprint 39**: Web Compliance (Cookies/RGPD/Legal), Seguridad de Cabeceras y Resiliencia Multi-Agente (Heartbeat & Fast Build) (T-209 a T-213). Formalizado como release `v1.35.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-39.md`.
- **Sprint 38**: Descubrimiento Dinámico de Capacidades, Priorización Proactiva por ROI Económico y Sincronización a Satélites (T-205 a T-208). Formalizado como release `v1.34.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-38.md`.
- **Sprint 37**: Orquestación Declarativa, Boot de Coordinador en Satélites, Regla de Umbral y Telemetría Eficiente (T-201 a T-204). Formalizado como release `v1.33.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-37.md`.
- **Sprint 36**: Gobernanza de Contexto, Tokenomics de Skills, Enrutamiento Asesor, Sandboxing no-root e Idea Validator (T-196 a T-200). Formalizado como release `v1.32.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-36.md`.
- **Sprint 35**: Tooling Homologation, Actualización Asistida de Satélites, Estandarización de Releases & Gobernanza de Credenciales (T-192 a T-195). Formalizado como release `v1.31.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-35.md`.
- **Sprint 34**: Hardening Determinista de Planning, Proyección Multi-Harness y Automejora (T-189 a T-191). Formalizado como release `v1.30.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-34.md`.
- Gobernanza de credenciales en la bóveda: arquitectura de `CLOUDFLARE_API_TOKEN` delimitada como transversal en `/shared` con override local por proyecto (T-195 en Sprint 35). La rotación física de claves en consolas queda como mantenimiento operativo a demanda del operador.
- **Sprint 33**: Estandarización Ops, Auditoría de Satélites, Hardening de Flujo Desatendido & UI Critique (T-183 a T-188). Formalizado como release `v1.29.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-33-core.md`.
- **Sprint 32**: Saneamiento Final de Motores, Soporte MCP Remoto, Integración DeepWiki & Rotación Hermes FreeLLMAPI (T-178 a T-182). Formalizado como release `v1.28.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-32-core.md`.
- **Sprint 31**: Gobernanza de Flota, Tooling Autónomo, Saneamiento de Motores & Diagnóstico de WhatsApp Bridge (T-172 a T-176). Formalizado como release `v1.27.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-31-core.md`.
- **Sprint 30**: Validación de Ejecución Autónoma sobre Trabajo Real: Nango OAuth, Remediación Homepage y Motor de Búsqueda Soberano (T-166 a T-171). Formalizado como release `v1.26.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-30-core.md`.
- **Sprint 29**: Cierre de Bane, Higiene de Cierre Completa y Adopción Estándar de Opción D (T-162 a T-164). Formalizado como release `v1.25.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-29-core.md`.
- **Sprint 28**: Autonomía Acotada (Opción D), Enrutado por Dificultad e Integración Soberana de Bane (T-155 a T-161). Formalizado como release `v1.24.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-28-core.md`.
- **Sprint 27**: Revisor Antigravity CLI, Observabilidad de Liveness y Paridad de Gobernanza (T-151 a T-154). Formalizado como release `v1.23.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-27-core.md`.
- **Sprint 26**: Cierre Determinista de Sprint y Hardening de Gobernanza (T-146 a T-150). Formalizado como release `v1.22.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-26-core.md`.
- **Sprint 25**: Despacho Paralelo Controlado (Piloto de Validación del Gate de Paralelismo) (T-141 a T-145). Formalizado como release `v1.21.0` en `multi-agent` con dictamen vinculante NO-GO (modo estrictamente secuencial ratificado). Ver `docs/sprints/_archived/sprint-25-core.md`.
- **Sprint 24**: Deliberación en producción durante un ciclo completo con el revisor vivo (T-137 a T-140). Formalizado como release `v1.20.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-24-core.md`.
- **Sprint 23**: Revisor Ejecutor con Orca ADE, Arbitraje Multi-Nivel y Verificación Autónoma (T-133 a T-136). Formalizado como release `v1.19.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-23-core.md`.
- **Sprint 22**: Resiliencia de Orquestación Multi-Agente, Puentes de Estado y Flujos Autónomos (T-128 a T-132). Formalizado como release `v1.18.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-22-core.md`.
- **Sprint 21**: Arquitectura Multi-Agente, Orquestación y Workflows (T-124 a T-127). Formalizado como release `v1.17.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-21-core.md`.
- **Sprint 20**: Deliberación Cruzada Autónoma y Executive Design Digest (T-119 a T-123). Formalizado como release `v1.16.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-20-core.md`.
- **Sprint 19**: Versiones, Honestidad del Escáner y Seguridad de Secretos (T-113 a T-118). Formalizado como release `v1.15.0` en `multi-agent`. Ver `docs/sprints/_archived/sprint-19-core.md`.
- **Sprint 18**: Corrección de Versiones, Higiene de Convenciones y Consolidación (T-106, T-108, T-109, T-110, T-112). Publicado en `main` como `v1.14.0` (tag `v1.14.0` sobre `cdb1566`).
- **Sprint 17**: Despacho Multi-Repo, Flujo de Worktrees y Punto de Entrada del Coordinador (T-104, T-107, T-105). Publicado en `main` como `v1.13.0`.
- **Sprint 16**: Frontera Portable y Saneado de Exposición (T-103).
- **Sprint 15**: Publicación Remota y Honestidad de los Scripts de Cierre (T-100, T-101, T-102).
- **Sprint 14**: Automejora y Confianza (T-091 a T-098)
  - [T-091] Regla de destilación y automejora procedimental (Self-Improvement Distillation) (M).
  - [T-092] Fix consistencia de secciones en `roadmap.md` y `audit-repo.sh` (HIGH) (S).
  - [T-093] Port de patrones estáticos de SkillSpector adaptado a `.agents/skills/` (M).
  - [T-094] Unificación de firma CLI con soporte `--path` en `audit-repo.sh` (S).
  - [T-095] Ciclo de vida de secretos: localizador, auditoría de bóveda, taxonomía, catálogo y materialización (L).
  - [T-096] Guidance operativo del working tree post-instalación en `install.sh` (S).
  - [T-097] Remediación inmediata y desbloqueo de Hermes en <nodo-inferencia> y <nodo-orquestacion> (M).
  - [T-098] Pre-flight de pasarelas de inferencia y formalización de la remediación (S).
- Sprint 13: Escalado, Distribución Universal del Core & Ciclo de Vida de Satélites (T-085 a T-090).
- Sprint 12: Core Hardening, Gobernanza & Pilotaje Portable (T-080 a T-084).
- Sprint 11: Core Hardening, Fleet Doctor & Descubrimiento 0-contexto (T-067 a T-079).
- Sprint 10: Homepage Fleet Observability, Perimetral Security & AI Telemetry (T-060 a T-065).
- Sprint 09: Multi-Agent Parallel Orchestration & Deterministic Goals Engine (T-054 a T-059).

## Próximo
- ✅ Automatizar la publicación de ramas de tarea (T-101, Sprint 15): `promote-to-main.sh` ya tiene `--push-source`, `--merge-commit` y `--pr`.
- ✅ Mapa global de flujos de Agent OS con niveles de zoom C4 (T-102, Sprint 15): `scripts/agent/generate-flow-map.sh` genera `docs/flow-map.md` + digest.
- ✅ **FIXES de `close-*.sh`** (T-100, Sprint 15) — resueltos:
  - `close-task.sh` actualiza el enlace de su fila al archivar (antes roto en T-094, T-095, T-096 y T-098).
  - `close-sprint.sh` hace staging acotado a sus propios ficheros y avisa de lo ajeno (antes commit `0 insertions / 0 deletions` en sprint-14).
- Rotar las 15 credenciales revocadas detectadas en la bóveda; requiere decidir si `CLOUDFLARE_API_TOKEN` es transversal o un token por zona. ⛔ BLOQUEADO hasta el veredicto del usuario — no entra a sprint sin acotación.
- ✅ Wrapper portable de copias no destructivas (`cp -n` vs `--update=none`) en `lib/portable-fs.sh` (T-110, sprint-18).
- ✅ Estandarización de variables de entorno y endpoints en `coolify-admin` / MCPs (T-183, Sprint 33).
- ✅ Impeccable critique: protocolo de auditoría y revisión de interfaces UI para satélites (T-187, Sprint 33).
- ✅ [T-043] Prospección periódica automatizada de herramientas Freemium / OSS para `tool-inventory` (S): resuelto y superado por `check-tooling-updates.sh` (T-174) y `tooling-advisor` (T-173, T-180).
- ✅ Auditorías automáticas del estado de salud de los scripts en proyectos hijos (T-184, Sprint 33).
- ✅ Refinamiento de workflows globales y estandarización de logs de ejecución (T-185, T-188, Sprint 33).

## Backlog
- ✅ Bloque F del paquete de gobernanza 2026-11-11 (captura en `docs/idea-inbox/_archived/2026-11-11-paquete-gobernanza-seguridad-contexto.md`): compuerta `templates/workflows/media-storyboard-gate.md` (guión de 5-6 fotogramas antes de renders pesados) y regla `.agents/rules/global/web-structured-data.md` (Schema.org / JSON-LD para satélites web). Implementado y completado en Sprint 46 (T-246).
- ✅ Manifest de assets regenerable en `close-sprint.sh` (idea de 2026-06-18, especificación en `docs/idea-inbox/_archived/2026-06-18-gestion-automatica-manifest.md`). Implementado y automatizado en Sprint 47 (T-249).
- ✅ Skill + CLI `bytebox-curator` para registrar snippets y comandos en ByteBox (idea de 2026-09-26, especificación en `docs/idea-inbox/_archived/2026-09-26-bytebox-curator.md`). Implementado con CLI `bytebox.sh` y skill soberana en Sprint 47 (T-250).
- Integración de Bane (Self-Hosted Deep Research) en el flujo de sprint planning (captura 2026-10-27, especificación en `docs/external-inbox/_archived/2026-10-27-bane-deep-research-in-sprint-planning.md`). Requiere contenedor Docker VPS y consumo de red. Backlog de Infraestructura de Flota / Satélites.
- Inspección estática/dinámica mediante servidores MCP de ingeniería inversa y sala blanca (patrón REA) (idea 2026-10-21, especificación en `docs/idea-inbox/_archived/2026-10-21-mcp-inspeccion-clean-room.md`). Ámbito específico de satélites de reversing y herramientas binarias; fuera del core $0.
- Visión Front-Door + Orca ADE + Knowledge Base Soberana (idea 2026-10-30, especificación en `docs/idea-inbox/_archived/2026-10-30-front-door-orca-kb-soberana.md`). Despacho remoto móvil y cola diferida. Backlog de arquitectura post-piloto bajo principio de parsimonia.

## Descartado
- Catálogo de ideas de vídeos técnicos (captura 2026-10-29, `docs/external-inbox/_archived/2026-10-29-captura-ideas-videos.md`): Evaluado y resuelto en Sprint 22 (`cascada de inferencia` implementada en T-130; ideas satélite fuera del core).
- PREV_TAG de `update-changelog.sh` por versión en vez de fecha (idea 2026-10-16, `docs/idea-inbox/_archived/2026-10-16-prev-tag-orden-version.md`): Ya implementado en T-114 (`--sort=-v:refname`) y validado en control plane.

## Deuda observada

- **`docs/architecture/control-plane-topology.md` incumple la política de
  `docs/critical-flows.md`.** El primero abre con un `[!IMPORTANT]` que prohíbe literales de
  infraestructura; el segundo está versionado en git desde `8b335c1` y contiene cuatro hostnames
  reales (`<host-local>`, `<nodo-inferencia>`, `<nodo-web>`, `<nodo-datos>`). Verificado en
  `HEAD`, `origin/main`, `origin/multi-agent` y `feat/sprint-11-core-planning`.
  **Detectado en T-102** (2026-10-13) al modelar el mapa de flujos y **sanado en T-103**:
  sus literales están sustituidos por marcadores genéricos. El mapa ya no podía propagarlos
  porque se genera desde `critical-flows.md` y nunca leyó ese fichero.
  ~~Sanear el documento existente~~ → hecho.

## Idea (2026-12-15): onboarding de inferencia para satélites

Al detectar el stack de un satélite sin pasarela de inferencia ni
arnés de despacho, ofrecer —nunca imponer ni instalar automático—
OmniRoute, FreeLLMAPI u OpenCode vía tooling-advisor, con decisión
del operador. El enrutamiento por tipo de tarea (T-294) es
agnóstico: mecanismo en el core, tabla de modelos en la
configuración local del satélite.
- **Sprint 56**: Session-start Gateway, MVP Tracker Gate, Hexagonal Adapters, Deliberation, Install/Sync Refactor. 🟡 En curso. Ver `docs/sprints/sprint-56.md`.
