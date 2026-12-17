# Changelog — Agent OS Core

Historial de cambios y releases del núcleo de Agent OS.

### 📋 Procedimiento de Versionado
1. **SemVer estándar**: El core utiliza Versionado Semántico (`MAJOR.MINOR.PATCH`).
2. **Versión Sprint 11**: Corresponde a la versión `1.10.0` (evolución y hardening del core sobre `1.9.0`).
3. **Momento de incremento**: La versión se incrementa formalmente en `changelog.md` al completar y cerrar cada sprint (o vía `close-sprint.sh`).
4. **Única fuente de verdad**: `changelog.md` es la única fuente canónica de versiones; no se duplica la versión estática en ningún otro archivo.
5. **Breaking Changes**: Los cambios breaking incrementan `MAJOR` (ej. `2.0.0`), documentándose con su correspondiente ADR en `docs/adrs/`.

## [1.50.0] — sprint-55 — 2026-12-17

### ✨ Features

- feat(T-297): cierre de tarea T-297 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #83 con CI 5/5]
- feat(T-297): satélite al catálogo único y huecos a idea-inbox
- feat(T-297): discover-fleet condicionado en plantilla de satélite
- feat(T-297): onboarding y coordinator-boot derivan al catálogo único
- feat(T-297): completar arranque único tras auditoría
- feat(T-297): planificación y arranque únicos
- feat(T-296): cierre de tarea T-296 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #82 con CI 5/5]
- feat(T-296): estados en un solo sitio y salidas con consumidor
- feat(T-296): worker sin skill del coordinador y model-auto quiet
- feat(T-295): cierre de tarea T-295 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #81 con CI 5/5]
- feat(T-295): completar planning determinista tras auditoría
- feat(T-295): planning y arranque deterministas
- feat(T-294): cierre de tarea T-294 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #80 con CI 5/5]
- feat(T-294): sprint-step completo y anotaciones de producción por rol
- feat(T-294): sprint-step.sh con guardia de rol, ledger y model-auto en escalera
- feat(T-293): cierre de tarea T-293 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #79 con CI verde]
- feat(T-293): release determinista con rango validado, dedup y target por SHA
- feat(T-292): cierre de tarea T-292 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #78 con CI 5/5]
- feat(T-292): sync honesto, exit parcial, last-sync bloqueante y backup preventivo
- feat(T-291): cierre de tarea T-291 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #77 con CI 5/5]
- feat(T-291): redacción obligatoria, sufijos sensibles con prefijo público e ignores justificados
- feat(T-289): cierre de tarea T-289 [override: deliberación SIN_REVISOR; aprobación del operador registrada; entrega verificada en PR #73 con CI 5/5]
- feat(T-289): job Sprint planning gate en CI sobre el sprint activo
- feat(T-289): fix close-task-override test to cd into temp repo
- feat(T-289): commit changes to close-task.sh and validate-sprint-planning.sh
- feat(T-289): add missing test files for worktree-dispatch, validate-sprint-planning, and close-task-override
- feat(T-289): agrega log-bypass.sh, validate-sprint-planning.sh y test suites
- feat(guard): juez desacoplado desde base protegida y strict real (T-288)
- feat(idea-capture): tests/test-capture-idea.sh
- feat(idea-capture): .agents/skills/idea-capture/SKILL.md
- feat(idea-capture): scripts/agent/capture-idea.sh
- feat(idea-capture): templates/workflows/idea.md
- feat(guard): mocks/overrides solo en test-mode, cierre con juez y caja acotada (T-287)
- feat(T-290): runner Python con conteo de tests >0 e inventario único de suites
- feat(bench): model-benchmark por tipo de tarea, tabla en routing-policy (T-294 adelantada)
- feat(T-286): cierre de tarea T-286
- feat(merge): ruta única a main y merge-conditional ligado a SHA (T-286) (#62)
- feat(T-285): cierre de tarea T-285
- feat(orchestrator): delegación vía arnés con modelo del inventario (T-285) (#54)

### 🐛 Bug Fixes

- fix: PREV_TAG sin asignar e informe final de sprint determinista
- fix(T-296): test sin borrar ledger y T3 real
- fix(T-295): restaurar bits ejecutables de scripts de planning
- fix(T-293): fixtures copian release-notes.sh y bootstrap sin tags acotado
- fix(T-293): restaurar bits ejecutables de scripts de release
- fix(T-291): restaurar bit ejecutable de security-scan.sh
- fix(T-289): stagear el sprint file antes del check Nada en stage
- fix(T-289): la guardia previa SIN_REVISOR respeta --override-reason con motivo
- fix(T-289): suite worktree-dispatch aislada del repo y del disco; check 36 con --reason
- fix(idea-capture): tests/test-capture-idea.sh
- fix(idea-capture): scripts/agent/capture-idea.sh
- fix(idea-capture): .agents/skills/idea-capture/SKILL.md
- fix(idea-capture): .agents/rules/global/mvp-focus-redirect.md
- fix(ci): runner unificado sin duplicar jobs de main, dedup por ruta (T-290)
- fix(dispatch): definir log() antes de las guardias de sprint

### 📚 Documentación

- docs(mvp): refuerzo test y evidencia
- docs(idea-inbox): compuerta de lanzamiento MVP tracker
- docs(rules): prueba de foco en mvp-focus-redirect
- docs(tasks): consolida caja y criterios de T-289 (override declarado y materialización)
- docs(close): cierre T-288 con override declarado (SIN_REVISOR)
- docs(inventory): actualiza gratuitos de OpenCode — 78 visibles / 65 free, +7 FreeLLMAPI (2026-12-16)
- docs(rules): caveman deriva a skill idea-capture
- docs: mover idea a idea-inbox
- docs(idea-inbox): adaptadores de harness
- docs(ideas): adaptadores de harness
- docs(tasks): herramientas de cauce en T-289
- docs(tasks): override declarado en T-289
- docs(tasks): sellar T-286b en el sprint 55 (fixture status CheckRun)
- docs(sprint-55): corregir registro T-294..T-297 (#61)
- docs(tasks): ampliar T-294 con la auditoría de tokens del coordinador (#60)
- docs(inventory): reprobe de modelos gratuitos — 37 tool_ok, 0 sin probe
- docs(tasks): T-294 sprint-step.sh, transiciones deterministas del coordinador (#59)
- docs(tasks): sellar en la base la ampliación de caja de T-285 (test-orchestration-delegation) (#56)
- docs(tasks): caja y criterios de la compuerta de materialización en T-289 (#55)
- docs(sprint): planificar Sprint 55 — endurecimiento del core, compuertas, CI y delegación (#53)
- docs(orchestrator): registrar T-285 (delegación vía arnés) y sprint-55 en el cierre del 54

### 🔧 Mantenimiento

- chore(bypass): registra override de cierre T-297 en el ledger (T-297)
- chore(bypass): registra override de cierre T-296 en el ledger (T-296)
- chore(bypass): registra override de cierre T-295 en el ledger (T-295)
- chore(bypass): registra override de cierre T-294 en el ledger (T-294)
- chore(bypass): registra override de cierre T-293 en el ledger (T-293)
- chore(bypass): registra override de cierre T-292 en el ledger (T-292)
- chore(bypass): registra override de cierre T-291 en el ledger (T-291)
- chore(sprint-55): registro T-294..T-297 en tabla y ampliación escalera de modelos en T-294
- chore(bypass): registra override de cierre T-289 en el ledger (T-289)
- chore(bypass): registra override de cierre T-288 en el ledger (T-288)
- chore: archive sprint-54 [v1.49.0]

### 📦 Otros

- ci(T-296): ignorar docs y markdown en el trigger de hygiene
- ci(T-296): dedup de workflows con concurrency y sin repeticiones
- test(T-292): exit parcial 3 es el contrato honesto con omisiones
- test(T-291): fixture de ignore con formato justificado
- test(rules): prueba de foco
- --task-id (T-287)
- --task-id (T-290)
- --task-id (T-286b)
- test(merge): fixture con status real de CheckRun + caso legacy (T-286b)
- test(orchestrator): suite determinista de delegación y enrutamiento (T-285) (#57)

## [1.49.0] — sprint-54 — 2026-12-15

### ✨ Features

- feat(ci): job Suites — descubrimiento completo de tests/ y tests/ops/ (T-284) (#49)
- feat(ci): job Suites — descubrimiento completo de tests/ y tests/ops/ (T-284) (#49)
- feat(promote): precedencia §11.1 en código — merge-conditional o gate humano (T-283) (#48)
- feat(promote): precedencia §11.1 en código — merge-conditional o gate humano (T-283) (#48)
- feat(merge): merge-conditional.sh verifica el Régimen A en código (T-282) (#46)
- feat(merge): merge-conditional.sh verifica el Régimen A en código (T-282) (#46)
- feat(dispatch): --worktree validado contra registro y gate plan-en-base (T-281) (#45)
- feat(dispatch): --worktree validado contra registro y gate plan-en-base (T-281) (#45)
- feat(verify-goal): juez fail-closed — allowlist desde la base, sin PASS vacuos (T-280) (#43)
- feat(verify-goal): juez fail-closed — allowlist desde la base, sin PASS vacuos (T-280) (#43)
- feat(security): completar security-scan — vars públicas no bloquean, assets excluidos (T-257) (#40)
- feat(orchestrator): formalizar Régimen Desatendido A — merge condicional y cierre obligatorio (#39)
- feat(security): improve security-scan.sh - reduce false positives, add compiled asset exclusions, use .security-scan-ignore (#37)
- feat(compliance): promote .security-scan-ignore and agnostic Shift-Left/GEO checks (#29)
- feat(dispatch): gate plan-en-base y dependencias en worktree-dispatch (#35)
- feat(release): close-sprint --release publica la GitHub Release del sprint y §14 en orchestrator (#34)
- feat(git): default worktree-dispatch base to origin/main and warn on stale branch (#31)
- feat(integration): standardize satellite integration profiles in orchestrator, promote-to-main and worktree-merge (#30)
- feat(sync): add bidirectional satellite-core signals, --skip-customized and manifest preservation (#28)
- feat(lifecycle): add sprint task guardrails, auto-tracking, post-merge close and --context-file (#27)
- feat(ui): add optional --vision critique via vision-describe.py (#26)
- feat(search): add FreeLLMAPI /v1/search automatic fallback to searxng-client.sh (#25)
- feat(ops): include modalities and reasoning in model-inventory.yaml (#24)
- feat(ops): add --probe-missing to opencode-models-cleanup.py with offline tests (#22)
- feat(ops): add read-only git-branch-audit.sh and lightweight close-sprint/close-task hooks (#21)
- feat(delegation): wire proactive inventory alert, rule links, workflows and dispatch JSONL report (#17)
- feat(ops): sonda read-only deployed-inventory.py y dedup T-247 (T-279, BORRADOR) (#14)
- feat(dispatch): add --auto-fallback with --max-fallbacks cap and explicit --skill injection (#12)
- feat(sprint-53): delegación Antigravity → OpenCode con inventario vivo (BORRADOR) (#9)
- feat(ops): inventario local de modelos gratuitos y evidencia e2e estricta
- feat(ops): T-273 capa declared inference-matrix
- feat(inference): T-271 cierra T-265 — Universal Auth shell, FreeLLMAPI 220/auto tools OK, OpenRouter 1000 RPD, reimporte GUI documentado
- feat(ops): disparo post-merge al VPS de Hermes (sync-core-vps)
- feat(ops): selector de OpenCode solo gratuitos verificados
- feat(sprint-52): materializar planning — task files T-268..T-273, sprint-52 y research
- feat(T-270): cierra tarea — CLI 0.45.21, servidor v0.167.26, lección de volúmenes en adaptador coolify-service
- feat(templates): actualizador seguro de stacks Docker Compose
- feat(templates): puente FreeLLMAPI reset-code a Brevo SMTP
- feat(sprint-50): plantilla SPRINT_TEMPLATE, cierre automatico y guardarrailes (T-259..T-261)
- feat(sprint-49): handoff directo desatendido (T-256) y limpieza inbox + orca-cli (T-257)
- feat(T-255): validacion e2e del flujo completo con workers opencode y minisprint demo
- feat(T-254): heuristica y rol evaluador de memoria arquitectonica con adr-advisor
- feat(T-253): compuerta pre-merge de diff con deliberate-plan en close-task
- feat(T-252): auditoria de gobernanza, roles y paralelismo en orchestration-report
- feat(T-251): endurecimiento y verificacion de promote-to-main con dry-run y suite completa
- feat(T-250): cliente cli bytebox.sh y skill bytebox-curator
- feat(T-249): generacion automatica de skills-manifest en close-sprint
- feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical
- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 🐛 Bug Fixes

- fix(test): ignore docs/llm-context in test-flow-opencode sandbox (#36)
- fix(sync): sync lib/*.py, use PREV_SYNC_SHA in --skip-customized and print actionable summary (#32)
- fix(ops): classify rate_limit and cooldown in probe_e2e and emit MODEL_PROBES_RETRY_READY in digest (#23)
- fix(verify-goal): run compound TEST_CMD with bash -c, resolve T-prefix task files, and forward --allowlist (#19)
- fix(dispatch): handle worktree-dispatch errors cleanly without KeyError and retry git .lock (#18)
- fix(sync): propagate ops/*.py, model-denylist.yaml and core delegation skills to satellites (#16)
- fix(sprint-53): self-derive REPO_ROOT, pass --instruction literally, check probe.date and expand denylist (#11)
- fix(hygiene): saneamiento de frontera portable — scanner 0 hallazgos (T-103)
- fix(sprint): ignorar reportes demo y trial en resolucion de sprint activo
- fix(tasks): remover skills reservadas de evaluacion en definicion de tareas
- fix(research): sanitizar referencia a URL de SearXNG para higiene de frontera

### 📚 Documentación

- docs(tasks): caja de T-284 en formato una-ruta-por-línea (juez fail-closed) (#51)
- docs(tasks): sellar en la base la ampliación de caja de T-284 (fixes CI) (#50)
- docs(tasks): sellar en la base la ampliacion de caja de T-283 (validate-control-plane) (#47)
- docs(tasks): precisar en la base la caja de T-281 (lib/plan-gate.sh) (#44)
- docs(tasks): sellar en la base la ampliacion de caja de T-280 (test-opencode-dispatch) (#42)
- docs(sprint-54): materializar planning de endurecimiento (T-280..T-284) (#41)
- docs: licencia MIT (#38)
- docs(orchestrator): informes con marcas [H]/[I]/[S], relevo y reglas nacidas de errores (#33)
- docs(session-start): make OpenCode delegation guardrail explicit in implementation phase (#20)
- docs(rules): regla global opencode-delegation + onboarding satélites + CI estricto (#15)
- docs(T-269): cierra tarea — adaptadores por clase y checker registry-driven reconciliados
- docs(T-268): cierra tarea — inventario y politica por clase reconciliados (29 entradas, Coolify sin auto-update)
- docs(T-268/T-269): reconciliacion documental y cierre formal
- docs(T-272): cierra tarea — Nemotron OK, Zhipu no disponible, Groq 1000 RPD, Kiro fuera de combos (confirmado en panel)
- docs(T-272): decision del operador — Kiro fuera de combos (inc. 2027-01-01, caso AWS, ToS)
- docs(T-272): registro Nemotron OK, Zhipu no disponible, Groq 1000 RPD confirmado, propuesta Kiro
- docs(tooling): declarar el adaptador Hermes existente y su adaptación al contrato
- docs(kanban): cerrar propuesta de max_in_progress con evidencia de aplicación
- docs(sprint-51): registrar merges y propuestas de concurrencia kanban y adaptador Hermes
- docs(tooling): manifiesto tooling-registry y propuesta de adaptador infisical-update (#8)
- docs(sprint-51): integrar E2E de inferencia y corregir probe Ollama (#7)
- docs(tooling-advisor): contrato de actualización vía adaptadores declarados (#6)
- docs(inferencia): sprint E2E de verificación, script matriz y habilidad (#5)
- docs(sprint-51): materializar planning — task files T-263..T-267, regimen Desatendida, roadmap e inbox
- docs(freellmapi): configuración, inventario YAML y script de revisión (#4)
- docs(omniroute): configuración del 2026-12-11 y script de revisión (#3)
- docs(planning): materializar sprint-46 y tareas T-243 a T-247

### 🔧 Mantenimiento

- chore(hygiene): archivar sprint-51/sprint-53 y eliminar e2e-matrix.json (#10)
- chore(homepage): actualizar config generada de la flota
- chore: archive sprint-50 [v1.46.0]
- chore(sprint-50): limpiar ruta personal en task-262 y marcar sprint-50 completado
- chore: archive sprint-49 [v1.45.0]
- chore(sprint-50): sellar regimen desatendido y aprobacion macro T-259..T-262
- chore(config): separar satellites.example.yaml y añadir satellites.yaml a .gitignore
- chore(sprint-49): sellar regimen desatendido y aprobacion macro T-256..T-258
- chore: archive sprint-48 [v1.44.0]
- chore(T-254): preparar task-254 y branch de trabajo
- chore(sprint-48): sellar regimen desatendido y aprobacion macro de tareas T-252..T-255
- chore(sprint-48): actualizar T-255 a prueba E2E con workers OpenCode y evaluador en mini-sprint demo
- chore(sprint-48): planificar sprint 48 y tareas T-252..T-255 con investigacion SearXNG
- chore: archive sprint-47 [v1.43.0]
- chore(sprint-47): planificar sprint 47 y tareas T-248..T-251
- chore: archive sprint-46 [v1.42.0]

### 📦 Otros

- ci: workflow de higiene, secretos y control plane (BORRADOR) (#13)

## [Unreleased]

### ✨ Features

- feat(verify-goal): juez fail-closed — allowlist desde la base, sin PASS vacuos (T-280)
- feat(dispatch): --worktree validado contra registro y gate plan-en-base con fuente única lib/plan-gate.sh, sprint/deps leídos de la base (T-281)
- feat(merge): merge-conditional.sh verifica en código las 7 condiciones del Régimen A (§11.1), fail-closed sin evidencia; consumible por promote (T-282)
- feat(promote): precedencia §11.1 sobre §8.2 en código — promover a main sin gate humano exige --merge-conditional PASS; staging-gate intacto (T-283)
- feat(ci): job Suites que descubre y corre todas las suites de tests/ y tests/ops/ con guardia anti-omisión; cero exclusiones — las 6 suites rojas solo-en-CI y las 2 preexistentes se arreglaron en la suite/el script bajo prueba (T-284)
- fix(ci): Bash 5.3 / imagen ubuntu-26.04 — asignación temporal antes de función ya no persiste; detect-stack/setup-profiles asignan+exportan antes de llamar; promote --dry-run sin pre-flight gh; audit-child resuelve el core real (no el propio satélite); fixtures sin dependencia de init.defaultBranch/config real/ruta /tmp hardcodeada (T-284)

## [1.48.0] — sprint-53 — 2026-12-13

### ✨ Features

- feat(sprint-53): delegación Antigravity → OpenCode con inventario vivo (BORRADOR) (#9)
- feat(ops): inventario local de modelos gratuitos y evidencia e2e estricta
- feat(ops): T-273 capa declared inference-matrix
- feat(inference): T-271 cierra T-265 — Universal Auth shell, FreeLLMAPI 220/auto tools OK, OpenRouter 1000 RPD, reimporte GUI documentado
- feat(ops): disparo post-merge al VPS de Hermes (sync-core-vps)
- feat(ops): selector de OpenCode solo gratuitos verificados
- feat(sprint-52): materializar planning — task files T-268..T-273, sprint-52 y research
- feat(T-270): cierra tarea — CLI 0.45.21, servidor v0.167.26, lección de volúmenes en adaptador coolify-service
- feat(templates): actualizador seguro de stacks Docker Compose
- feat(templates): puente FreeLLMAPI reset-code a Brevo SMTP
- feat(sprint-50): plantilla SPRINT_TEMPLATE, cierre automatico y guardarrailes (T-259..T-261)
- feat(sprint-49): handoff directo desatendido (T-256) y limpieza inbox + orca-cli (T-257)
- feat(T-255): validacion e2e del flujo completo con workers opencode y minisprint demo
- feat(T-254): heuristica y rol evaluador de memoria arquitectonica con adr-advisor
- feat(T-253): compuerta pre-merge de diff con deliberate-plan en close-task
- feat(T-252): auditoria de gobernanza, roles y paralelismo en orchestration-report
- feat(T-251): endurecimiento y verificacion de promote-to-main con dry-run y suite completa
- feat(T-250): cliente cli bytebox.sh y skill bytebox-curator
- feat(T-249): generacion automatica de skills-manifest en close-sprint
- feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical
- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 🐛 Bug Fixes

- fix(hygiene): saneamiento de frontera portable — scanner 0 hallazgos (T-103)
- fix(sprint): ignorar reportes demo y trial en resolucion de sprint activo
- fix(tasks): remover skills reservadas de evaluacion en definicion de tareas
- fix(research): sanitizar referencia a URL de SearXNG para higiene de frontera

### 📚 Documentación

- docs(sprints): normalize sprint-51 and sprint-53 status to ✅ Completado for archival
- docs(T-269): cierra tarea — adaptadores por clase y checker registry-driven reconciliados
- docs(T-268): cierra tarea — inventario y politica por clase reconciliados (29 entradas, Coolify sin auto-update)
- docs(T-268/T-269): reconciliacion documental y cierre formal
- docs(T-272): cierra tarea — Nemotron OK, Zhipu no disponible, Groq 1000 RPD, Kiro fuera de combos (confirmado en panel)
- docs(T-272): decision del operador — Kiro fuera de combos (inc. 2027-01-01, caso AWS, ToS)
- docs(T-272): registro Nemotron OK, Zhipu no disponible, Groq 1000 RPD confirmado, propuesta Kiro
- docs(tooling): declarar el adaptador Hermes existente y su adaptación al contrato
- docs(kanban): cerrar propuesta de max_in_progress con evidencia de aplicación
- docs(sprint-51): registrar merges y propuestas de concurrencia kanban y adaptador Hermes
- docs(tooling): manifiesto tooling-registry y propuesta de adaptador infisical-update (#8)
- docs(sprint-51): integrar E2E de inferencia y corregir probe Ollama (#7)
- docs(tooling-advisor): contrato de actualización vía adaptadores declarados (#6)
- docs(inferencia): sprint E2E de verificación, script matriz y habilidad (#5)
- docs(sprint-51): materializar planning — task files T-263..T-267, regimen Desatendida, roadmap e inbox
- docs(freellmapi): configuración, inventario YAML y script de revisión (#4)
- docs(omniroute): configuración del 2026-12-11 y script de revisión (#3)
- docs(planning): materializar sprint-46 y tareas T-243 a T-247

### 🔧 Mantenimiento

- chore: archive sprint-51 [v1.47.0]
- chore(homepage): actualizar config generada de la flota
- chore: archive sprint-50 [v1.46.0]
- chore(sprint-50): limpiar ruta personal en task-262 y marcar sprint-50 completado
- chore: archive sprint-49 [v1.45.0]
- chore(sprint-50): sellar regimen desatendido y aprobacion macro T-259..T-262
- chore(config): separar satellites.example.yaml y añadir satellites.yaml a .gitignore
- chore(sprint-49): sellar regimen desatendido y aprobacion macro T-256..T-258
- chore: archive sprint-48 [v1.44.0]
- chore(T-254): preparar task-254 y branch de trabajo
- chore(sprint-48): sellar regimen desatendido y aprobacion macro de tareas T-252..T-255
- chore(sprint-48): actualizar T-255 a prueba E2E con workers OpenCode y evaluador en mini-sprint demo
- chore(sprint-48): planificar sprint 48 y tareas T-252..T-255 con investigacion SearXNG
- chore: archive sprint-47 [v1.43.0]
- chore(sprint-47): planificar sprint 47 y tareas T-248..T-251
- chore: archive sprint-46 [v1.42.0]

## [1.47.0] — sprint-51 — 2026-12-13

### ✨ Features

- feat(sprint-53): delegación Antigravity → OpenCode con inventario vivo (BORRADOR) (#9)
- feat(ops): inventario local de modelos gratuitos y evidencia e2e estricta
- feat(ops): T-273 capa declared inference-matrix
- feat(inference): T-271 cierra T-265 — Universal Auth shell, FreeLLMAPI 220/auto tools OK, OpenRouter 1000 RPD, reimporte GUI documentado
- feat(ops): disparo post-merge al VPS de Hermes (sync-core-vps)
- feat(ops): selector de OpenCode solo gratuitos verificados
- feat(sprint-52): materializar planning — task files T-268..T-273, sprint-52 y research
- feat(T-270): cierra tarea — CLI 0.45.21, servidor v0.167.26, lección de volúmenes en adaptador coolify-service
- feat(templates): actualizador seguro de stacks Docker Compose
- feat(templates): puente FreeLLMAPI reset-code a Brevo SMTP
- feat(sprint-50): plantilla SPRINT_TEMPLATE, cierre automatico y guardarrailes (T-259..T-261)
- feat(sprint-49): handoff directo desatendido (T-256) y limpieza inbox + orca-cli (T-257)
- feat(T-255): validacion e2e del flujo completo con workers opencode y minisprint demo
- feat(T-254): heuristica y rol evaluador de memoria arquitectonica con adr-advisor
- feat(T-253): compuerta pre-merge de diff con deliberate-plan en close-task
- feat(T-252): auditoria de gobernanza, roles y paralelismo en orchestration-report
- feat(T-251): endurecimiento y verificacion de promote-to-main con dry-run y suite completa
- feat(T-250): cliente cli bytebox.sh y skill bytebox-curator
- feat(T-249): generacion automatica de skills-manifest en close-sprint
- feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical
- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 🐛 Bug Fixes

- fix(hygiene): saneamiento de frontera portable — scanner 0 hallazgos (T-103)
- fix(sprint): ignorar reportes demo y trial en resolucion de sprint activo
- fix(tasks): remover skills reservadas de evaluacion en definicion de tareas
- fix(research): sanitizar referencia a URL de SearXNG para higiene de frontera

### 📚 Documentación

- docs(sprints): normalize sprint-51 and sprint-53 status to ✅ Completado for archival
- docs(T-269): cierra tarea — adaptadores por clase y checker registry-driven reconciliados
- docs(T-268): cierra tarea — inventario y politica por clase reconciliados (29 entradas, Coolify sin auto-update)
- docs(T-268/T-269): reconciliacion documental y cierre formal
- docs(T-272): cierra tarea — Nemotron OK, Zhipu no disponible, Groq 1000 RPD, Kiro fuera de combos (confirmado en panel)
- docs(T-272): decision del operador — Kiro fuera de combos (inc. 2027-01-01, caso AWS, ToS)
- docs(T-272): registro Nemotron OK, Zhipu no disponible, Groq 1000 RPD confirmado, propuesta Kiro
- docs(tooling): declarar el adaptador Hermes existente y su adaptación al contrato
- docs(kanban): cerrar propuesta de max_in_progress con evidencia de aplicación
- docs(sprint-51): registrar merges y propuestas de concurrencia kanban y adaptador Hermes
- docs(tooling): manifiesto tooling-registry y propuesta de adaptador infisical-update (#8)
- docs(sprint-51): integrar E2E de inferencia y corregir probe Ollama (#7)
- docs(tooling-advisor): contrato de actualización vía adaptadores declarados (#6)
- docs(inferencia): sprint E2E de verificación, script matriz y habilidad (#5)
- docs(sprint-51): materializar planning — task files T-263..T-267, regimen Desatendida, roadmap e inbox
- docs(freellmapi): configuración, inventario YAML y script de revisión (#4)
- docs(omniroute): configuración del 2026-12-11 y script de revisión (#3)
- docs(planning): materializar sprint-46 y tareas T-243 a T-247

### 🔧 Mantenimiento

- chore(homepage): actualizar config generada de la flota
- chore: archive sprint-50 [v1.46.0]
- chore(sprint-50): limpiar ruta personal en task-262 y marcar sprint-50 completado
- chore: archive sprint-49 [v1.45.0]
- chore(sprint-50): sellar regimen desatendido y aprobacion macro T-259..T-262
- chore(config): separar satellites.example.yaml y añadir satellites.yaml a .gitignore
- chore(sprint-49): sellar regimen desatendido y aprobacion macro T-256..T-258
- chore: archive sprint-48 [v1.44.0]
- chore(T-254): preparar task-254 y branch de trabajo
- chore(sprint-48): sellar regimen desatendido y aprobacion macro de tareas T-252..T-255
- chore(sprint-48): actualizar T-255 a prueba E2E con workers OpenCode y evaluador en mini-sprint demo
- chore(sprint-48): planificar sprint 48 y tareas T-252..T-255 con investigacion SearXNG
- chore: archive sprint-47 [v1.43.0]
- chore(sprint-47): planificar sprint 47 y tareas T-248..T-251
- chore: archive sprint-46 [v1.42.0]

## [Unreleased]

### ✨ Features

- feat(ops): `deployed-inventory.py` inventaría en solo lectura los servicios desplegados en la flota por SSH, los cruza con `tooling-registry.yaml` y compara tag fijado o digest contra GitHub/Docker Hub/GHCR/PyPI; distingue actualización confirmada, al día, auto-gestionado (Coolify), construido en local y no verificado. `check-tooling-updates.sh` lo usa por defecto y conserva `--local` para los CLIs.
- feat(templates): puente FreeLLMAPI reset-code → Brevo SMTP (`templates/freellmapi/reset-notify/`)
- feat(templates): actualizador seguro de stacks Docker Compose con backup, health check, rollback y timer semanal (`templates/compose-update/`)
- feat(ops): `opencode-models-cleanup.py --inventory-out` genera un inventario persistido solo de modelos gratuitos en `.agents/config/model-inventory.yaml` del repo actual (gitignored; cada satélite lo regenera, YAML/JSON por ruta) con contexto, salida, tools, precio, valores declarados y último probe; los fallos temporales (rate-limit/cooldown/timeout/5xx) se marcan `temporary` y nunca se usan para ocultar modelos.

### 🐛 Fixes / Operación

- fix(T-247): el test de deduplicación de propuestas usa un `_archived/` sintético y el flag offline `--dedup-check`, sin depender de releases vivos ni de red. `proposal_is_archived` es reutilizable por la generación de inbox.
- fix(tooling-registry): corrige las imágenes GHCR de FreeLLMAPI, Homepage y Umami, y declara alias de proyecto/contenedor de Coolify (Outbid, Finca Adama) para que el inventario desplegado localice los servicios reales.
- fix(opencode-models): `--apply` ya no deshabilita proveedores ni oculta modelos por fallos temporales del probe (429/cooldown/timeout/5xx); solo un fallo duro (auth/acceso/consentimiento/respuesta incompleta) cuenta como evidencia e2e.
- feat(T-270): Infisical CLI `0.45.14 → 0.45.21` y servidor `v0.154.6 → v0.167.26` (tag fijado) con backup fresco verificado (`pg_restore --list rc=0`), esquema `public` de 216 tablas, `/api/status` 200 y verificación de identidad post-upgrade (`infisical run`, `COOLIFY_API_KEY=presente` en `prod/Agencia_IA`).
- fix(coolify-service): precondición de nombres de volumen antes/después en `stack-update-coolify.sh`. El primer `--apply` vía API duplicó el prefijo de los volúmenes del servicio (`…_…-pg-data`, nuevo y vacío) y creó filas duplicadas en `local_persistent_volumes`; la DB quedó vacía (401 Universal Auth). Recuperación sin restaurar dump: rollback a `v0.154.6` + volumen original, eliminación de filas duplicadas, re-apply cambiando solo el tag en disco y en el registro de Coolify.
- docs(infisical-secrets): causas e2e verificadas del bloqueo de acceso — dominio vigente frente a sslip stale, bootstrap de identidad por nodo, `--domain` con sufijo `/api`, `secret-locate.sh` cuando una clave no aparece, y prohibición dura de imprimir secretos en informes.

## [1.46.0] — sprint-50 — 2026-12-08

### ✨ Features

- feat(sprint-50): plantilla SPRINT_TEMPLATE, cierre automatico y guardarrailes (T-259..T-261)
- feat(sprint-49): handoff directo desatendido (T-256) y limpieza inbox + orca-cli (T-257)
- feat(T-255): validacion e2e del flujo completo con workers opencode y minisprint demo
- feat(T-254): heuristica y rol evaluador de memoria arquitectonica con adr-advisor
- feat(T-253): compuerta pre-merge de diff con deliberate-plan en close-task
- feat(T-252): auditoria de gobernanza, roles y paralelismo en orchestration-report
- feat(T-251): endurecimiento y verificacion de promote-to-main con dry-run y suite completa
- feat(T-250): cliente cli bytebox.sh y skill bytebox-curator
- feat(T-249): generacion automatica de skills-manifest en close-sprint
- feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical
- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 🐛 Bug Fixes

- fix(sprint): ignorar reportes demo y trial en resolucion de sprint activo
- fix(tasks): remover skills reservadas de evaluacion en definicion de tareas
- fix(research): sanitizar referencia a URL de SearXNG para higiene de frontera

### 📚 Documentación

- docs(planning): materializar sprint-46 y tareas T-243 a T-247

### 🔧 Mantenimiento

- chore(sprint-50): limpiar ruta personal en task-262 y marcar sprint-50 completado
- chore: archive sprint-49 [v1.45.0]
- chore(sprint-50): sellar regimen desatendido y aprobacion macro T-259..T-262
- chore(config): separar satellites.example.yaml y añadir satellites.yaml a .gitignore
- chore(sprint-49): sellar regimen desatendido y aprobacion macro T-256..T-258
- chore: archive sprint-48 [v1.44.0]
- chore(T-254): preparar task-254 y branch de trabajo
- chore(sprint-48): sellar regimen desatendido y aprobacion macro de tareas T-252..T-255
- chore(sprint-48): actualizar T-255 a prueba E2E con workers OpenCode y evaluador en mini-sprint demo
- chore(sprint-48): planificar sprint 48 y tareas T-252..T-255 con investigacion SearXNG
- chore: archive sprint-47 [v1.43.0]
- chore(sprint-47): planificar sprint 47 y tareas T-248..T-251
- chore: archive sprint-46 [v1.42.0]

## [1.45.0] — sprint-49 — 2026-12-08

### ✨ Features

- feat(sprint-50): plantilla SPRINT_TEMPLATE, cierre automatico y guardarrailes (T-259..T-261)
- feat(sprint-49): handoff directo desatendido (T-256) y limpieza inbox + orca-cli (T-257)
- feat(T-255): validacion e2e del flujo completo con workers opencode y minisprint demo
- feat(T-254): heuristica y rol evaluador de memoria arquitectonica con adr-advisor
- feat(T-253): compuerta pre-merge de diff con deliberate-plan en close-task
- feat(T-252): auditoria de gobernanza, roles y paralelismo en orchestration-report
- feat(T-251): endurecimiento y verificacion de promote-to-main con dry-run y suite completa
- feat(T-250): cliente cli bytebox.sh y skill bytebox-curator
- feat(T-249): generacion automatica de skills-manifest en close-sprint
- feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical
- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 🐛 Bug Fixes

- fix(sprint): ignorar reportes demo y trial en resolucion de sprint activo
- fix(tasks): remover skills reservadas de evaluacion en definicion de tareas
- fix(research): sanitizar referencia a URL de SearXNG para higiene de frontera

### 📚 Documentación

- docs(planning): materializar sprint-46 y tareas T-243 a T-247

### 🔧 Mantenimiento

- chore(sprint-50): sellar regimen desatendido y aprobacion macro T-259..T-262
- chore(config): separar satellites.example.yaml y añadir satellites.yaml a .gitignore
- chore(sprint-49): sellar regimen desatendido y aprobacion macro T-256..T-258
- chore: archive sprint-48 [v1.44.0]
- chore(T-254): preparar task-254 y branch de trabajo
- chore(sprint-48): sellar regimen desatendido y aprobacion macro de tareas T-252..T-255
- chore(sprint-48): actualizar T-255 a prueba E2E con workers OpenCode y evaluador en mini-sprint demo
- chore(sprint-48): planificar sprint 48 y tareas T-252..T-255 con investigacion SearXNG
- chore: archive sprint-47 [v1.43.0]
- chore(sprint-47): planificar sprint 47 y tareas T-248..T-251
- chore: archive sprint-46 [v1.42.0]

## [1.44.0] — sprint-48 — 2026-11-30

### ✨ Features

- feat(T-255): validacion e2e del flujo completo con workers opencode y minisprint demo
- feat(T-254): heuristica y rol evaluador de memoria arquitectonica con adr-advisor
- feat(T-253): compuerta pre-merge de diff con deliberate-plan en close-task
- feat(T-252): auditoria de gobernanza, roles y paralelismo en orchestration-report
- feat(T-251): endurecimiento y verificacion de promote-to-main con dry-run y suite completa
- feat(T-250): cliente cli bytebox.sh y skill bytebox-curator
- feat(T-249): generacion automatica de skills-manifest en close-sprint
- feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical
- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 🐛 Bug Fixes

- fix(sprint): ignorar reportes demo y trial en resolucion de sprint activo
- fix(tasks): remover skills reservadas de evaluacion en definicion de tareas
- fix(research): sanitizar referencia a URL de SearXNG para higiene de frontera

### 📚 Documentación

- docs(planning): materializar sprint-46 y tareas T-243 a T-247

### 🔧 Mantenimiento

- chore(T-254): preparar task-254 y branch de trabajo
- chore(sprint-48): sellar regimen desatendido y aprobacion macro de tareas T-252..T-255
- chore(sprint-48): actualizar T-255 a prueba E2E con workers OpenCode y evaluador en mini-sprint demo
- chore(sprint-48): planificar sprint 48 y tareas T-252..T-255 con investigacion SearXNG
- chore: archive sprint-47 [v1.43.0]
- chore(sprint-47): planificar sprint 47 y tareas T-248..T-251
- chore: archive sprint-46 [v1.42.0]

## [1.43.0] — sprint-47 — 2026-11-30

### ✨ Features

- feat(T-251): endurecimiento y verificacion de promote-to-main con dry-run y suite completa
- feat(T-250): cliente cli bytebox.sh y skill bytebox-curator
- feat(T-249): generacion automatica de skills-manifest en close-sprint
- feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical
- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 📚 Documentación

- docs(planning): materializar sprint-46 y tareas T-243 a T-247

### 🔧 Mantenimiento

- chore(sprint-47): planificar sprint 47 y tareas T-248..T-251
- chore: archive sprint-46 [v1.42.0]

## [1.42.0] — sprint-46 — 2026-11-29

### ✨ Features

- feat(T-247): deduplicacion de inbox, validacion integral control plane y cierre de sprint
- feat(T-246): aislamiento de workers en contenedor no-root y bloque f
- feat(T-245): auditoria dinamica de uis publicas con playwright y axe-core
- feat(T-244): remediacion de hallazgos del revisor adversarial en scripts core
- feat(T-243): activacion operativa de paralelismo C=2 y merge multi-carril

### 📚 Documentación

- docs(planning): materializar sprint-46 y tareas T-243 a T-247

## [1.41.0] — sprint-45 — 2026-11-29

### ✨ Features

- feat(T-242): absorcion de actualizaciones de flota (hermes e infisical) y validacion integral
- feat(T-240): bateria de calibracion de paralelismo de workers (C=2 y hydrogen)
- feat(T-239): auditoria heuristica de seguridad para uis publicas
- feat(T-238): revisor adversarial con hydrogen y auditoria de diffs
- feat: promote brevo-transactional-email (skill) from romensuarez-web
- feat: promote cloudflare-admin (skill) from romensuarez-web
- feat: promote twenty-crm-admin (skill) from romensuarez-web

### 🐛 Bug Fixes

- fix(T-241): correccion de anomalias del harness del core
- fix(homepage): support direct url in infisical, healthz ping in twenty, and portfolio card

### 📚 Documentación

- docs(planning): materializar sprint-45 y tareas T-238 a T-242
- docs(skills): catalog twenty-crm-admin, cloudflare-admin and brevo-transactional-email in skills-manifest

## [1.40.0] — sprint-44 — 2026-11-21

### ✨ Features

- feat(T-237): control plane validation sprint 44
- feat(T-236): orca reactive wait optimization
- feat(T-235): orca bot identities bridge
- feat(T-234): skill orca cli v1 4 268
- feat(T-233): fleet tooling update
- feat(fleet): homologacion de versiones de tooling de flota (T-232)
- feat(homepage): despliegue en vivo y verificacion en <nodo-orquestacion> vps (T-231)
- feat(homepage): soporte multihost y stack completo en generador de dashboard (T-230)
- feat(telemetry): despliegue de glances web en vps <nodo-inferencia> via tailscale (T-229)
- feat(fleet): declaracion integral del stack auditado en fleet.yaml (T-228)
- feat(workflow): blindar honestidad de fuentes y URLs en research de sprint-planning

### 🐛 Bug Fixes

- fix(control-plane): sanear frontera portable con marcadores genericos en sprint-43 y task files
- fix(fleet): resolucion multinivel en cascada para searxng, nango y hermes
- fix(tooling): deduplicar propuestas y purgar borradores de versiones obsoletas en idea-inbox

### 🔧 Mantenimiento

- chore(sprint): formalizar sprint 44 e instanciar tareas T-233 a T-237
- chore: archive sprint-43 [v1.39.0]
- chore(sprint): abrir sprint-43 dashboard operativo, stack coolify y telemetria <nodo-inferencia> (T-228 a T-232)

## [1.39.0] — sprint-43 — 2026-11-18

### ✨ Features

- feat(fleet): homologacion de versiones de tooling de flota (T-232)
- feat(homepage): despliegue en vivo y verificacion en <nodo-orquestacion> vps (T-231)
- feat(homepage): soporte multihost y stack completo en generador de dashboard (T-230)
- feat(telemetry): despliegue de glances web en vps <nodo-inferencia> via tailscale (T-229)
- feat(fleet): declaracion integral del stack auditado en fleet.yaml (T-228)
- feat(workflow): blindar honestidad de fuentes y URLs en research de sprint-planning

### 🐛 Bug Fixes

- fix(control-plane): sanear frontera portable con marcadores genericos en sprint-43 y task files
- fix(fleet): resolucion multinivel en cascada para searxng, nango y hermes
- fix(tooling): deduplicar propuestas y purgar borradores de versiones obsoletas en idea-inbox

### 🔧 Mantenimiento

- chore(sprint): abrir sprint-43 dashboard operativo, stack coolify y telemetria <nodo-inferencia> (T-228 a T-232)

## [1.38.0] — sprint-42 — 2026-11-15

### ✨ Features

- feat(T-227): cierre de tarea T-227
- feat(T-226): cierre de tarea T-226
- feat(T-225): cierre de tarea T-225
- feat(T-224): cierre de tarea T-224

### 📚 Documentación

- docs(templates): explicitar contrato de contribucion bidireccional y contribute.sh en AGENTS.md de satelites

### 🔧 Mantenimiento

- chore(sprint): abrir sprint-42 hermes vps autonomia, auto-sync core y contratos operativos (T-224 a T-227)

## [1.37.0] — sprint-41 — 2026-11-14

### ✨ Features

- feat(T-223): cierre de tarea T-223
- feat(T-222): cierre de tarea T-222
- feat(T-221): cierre de tarea T-221
- feat(T-220): cierre de tarea T-220
- feat(T-219): cierre de tarea T-219

### 🔧 Mantenimiento

- chore(sprint): abrir sprint-41 orquestacion, sincronizacion y universalizacion (T-219 a T-223)

## [1.36.0] — sprint-40 — 2026-11-14

### ✨ Features

- feat(validation): validacion E2E del conserje y ensayo de flota con failover en vivo (T-218)
- feat(observability): cronjobs de monitoreo proactivo y briefing matutino en whatsapp (T-217)
- feat(hermes): despliegue de hermes-concierge bridge y failover de cuentas (T-216)
- feat(infra): despliegue de harness y autenticacion dual google pro en nodo-inferencia (T-215)
- feat(infra): sincronizacion de agent-os v1.35.0 y 31 skills en nodo-inferencia (T-214)

### 📚 Documentación

- docs(sprint): planificar sprint-40 (T-214 a T-218) hermes conserje y flota autonoma

## [1.35.0] — sprint-39 — 2026-11-13

### ✨ Features

- feat(satellites): ensayo E2E de web compliance y sincronizacion en annascheer-web (T-213)
- feat(orchestration): desacoplamiento de build en worktrees y flag --fast en verify-goal.sh (T-212)
- feat(orchestration): protocolo de latidos proactivos (Heartbeats) y telemetria anti-ansiedad (T-211)
- feat(scripts): herramienta determinista audit-web-compliance.sh y actualizacion de activos (T-210)
- feat(skills): skill web-compliance para cookies, legal y cabeceras (T-209)

### 📚 Documentación

- docs(sprint): planificar sprint-39 (T-209 a T-213) web compliance y resiliencia multi-agente

## [1.34.0] — sprint-38 — 2026-11-13

### ✨ Features

- feat(rules): regla global de priorizacion ROI-first y sesgo anti-actividad (T-207)
- feat(telemetry): reporte de modelos y sincronizacion a satelite (T-206)
- feat(coordination): protocolo dinamico de modelos y reporte de rendicion (T-205)
- feat(validation): ensayo E2E en satelite real annascheer-web (T-204)
- feat(telemetry): contrato de retorno compacto y script orchestration-report (T-203)
- feat(orchestration): playbooks declarativos y regla de umbral de 3 archivos (T-202)
- feat(satellites): plantilla AGENTS.md y regla de boot proactivo del coordinador (T-201)
- feat(fleet): resolución jerárquica de fleet.yaml con fallback global ~/.agents/config/
- feat(skills): skill idea-validator con veredicto de viabilidad 1–10 (T-200)
- feat(skills): skill idea-validator con veredicto de viabilidad 1–10 (T-200)
- feat(security): regla sandbox no-root y skill security-audit (T-199)
- feat(security): regla sandbox no-root y skill security-audit (T-199)
- feat(inference): rol /advisor en routing-policy y proveedores DeepSeek/NIM en FreeLLMAPI (T-198)
- feat(inference): rol /advisor en routing-policy y proveedores DeepSeek/NIM en FreeLLMAPI (T-198)
- feat(tooling): auditoría de tokenomics y skills huérfanas con --context (T-197)
- feat(tooling): auditoría de tokenomics y skills huérfanas con --context (T-197)
- feat(rules): jerarquía de conocimiento y regla anti-AI-slop (T-196)
- feat(secrets): desbloqueo y delimitación de alcance para cloudflare api token (T-195)
- feat(releases): estandarización de changelog, github releases y version universal (T-194)
- feat(satellites): actualización asistida de agent-os con dry-run y plan de impacto (T-193)
- feat(tooling): homologación integral de tooling upstream y detección remota en VPS (T-192)
- feat(T-191): cierre de tarea T-191
- feat(T-191): sonda determinista de automejora en planning con canalización a idea-inbox
- feat(T-190): cierre de tarea T-190
- feat(T-190): adaptadores estáticos multi-harness con proyección determinista y test fail-closed
- feat(T-189): cierre de tarea T-189
- feat(T-189): hardening determinista de sprint-planning y unificación de régimen Desatendida

### 🐛 Bug Fixes

- fix(review): desambiguar directiva skills.forbidden entre revisor y coder en generate-reviewer-spec.sh
- fix(deliberation): calibración de esfuerzo y timeout en agy revisor Tier 1
- fix(releases): normalización de urls remotas con alias ssh en update-changelog
- fix(sprint): cálculo determinista de TAREA_SIGUIENTE_ID en check-sprint.sh e invariante en planning
- fix(harness): proyección de agent build en adaptadores opencode y desambiguación de placeholders en planning
- fix(planning): discriminación determinista de core vs satélite en check-sprint y salvaguarda en sync.sh
- fix(planning): ventana de decisión A/B en Paso 7 y eliminación de restricción read-only en adaptadores OpenCode

### 📚 Documentación

- docs(sprint): ampliar sprint-38 con investigacion, regla ROI-first y sincronizacion universal (T-207, T-208)
- docs(sprint): planificar sprint-38
- docs(sprint): planificar sprint-37
- docs(workflows): formalizar criterios de modelado de carriles DAG y concurrencia multi-agente
- docs(tasks): integración de research scout/SearXNG en task-200 (T-200)
- docs(tasks): integración de research scout/SearXNG en task-199 (T-199)
- docs(tasks): integración de research SearXNG/scout en task-198 (T-198)
- docs(tasks): integración de research scout en task-197 (T-197)
- docs(rules): jerarquía de conocimiento y regla anti-AI-slop (T-196)
- docs(tasks): integración de research scout en task-196 (T-196)
- docs(idea-inbox): propuesta estratégica de gobernanza de contexto, sandboxing, inferencia y estándares web
- docs(sprint-34): cierre formal de sprint-34 y registro de hardening empírico T-189/T-190
- docs(sprint-34): formalización de sprint 34 y contratos de tarea T-189, T-190 y T-191

### 🔧 Mantenimiento

- chore: archive sprint-37 [v1.33.0]
- chore: archive sprint-36 [v1.32.0]
- chore(sprint-36): formalización y sellado de sprint-36 en régimen Desatendido
- chore: archive sprint-35 [v1.31.0]
- chore(sprint-35): formalización y sellado de sprint-35 en régimen Desatendido
- chore: archive sprint-34 [v1.30.0]

### 📦 Otros

- test(control-plane): fix pipefail SIGPIPE al capturar help de check-tooling-updates.sh

## [1.33.0] — sprint-37 — 2026-11-12

### ✨ Features

- feat(validation): ensayo E2E en satelite real annascheer-web (T-204)
- feat(telemetry): contrato de retorno compacto y script orchestration-report (T-203)
- feat(orchestration): playbooks declarativos y regla de umbral de 3 archivos (T-202)
- feat(satellites): plantilla AGENTS.md y regla de boot proactivo del coordinador (T-201)
- feat(fleet): resolución jerárquica de fleet.yaml con fallback global ~/.agents/config/
- feat(skills): skill idea-validator con veredicto de viabilidad 1–10 (T-200)
- feat(skills): skill idea-validator con veredicto de viabilidad 1–10 (T-200)
- feat(security): regla sandbox no-root y skill security-audit (T-199)
- feat(security): regla sandbox no-root y skill security-audit (T-199)
- feat(inference): rol /advisor en routing-policy y proveedores DeepSeek/NIM en FreeLLMAPI (T-198)
- feat(inference): rol /advisor en routing-policy y proveedores DeepSeek/NIM en FreeLLMAPI (T-198)
- feat(tooling): auditoría de tokenomics y skills huérfanas con --context (T-197)
- feat(tooling): auditoría de tokenomics y skills huérfanas con --context (T-197)
- feat(rules): jerarquía de conocimiento y regla anti-AI-slop (T-196)
- feat(secrets): desbloqueo y delimitación de alcance para cloudflare api token (T-195)
- feat(releases): estandarización de changelog, github releases y version universal (T-194)
- feat(satellites): actualización asistida de agent-os con dry-run y plan de impacto (T-193)
- feat(tooling): homologación integral de tooling upstream y detección remota en VPS (T-192)
- feat(T-191): cierre de tarea T-191
- feat(T-191): sonda determinista de automejora en planning con canalización a idea-inbox
- feat(T-190): cierre de tarea T-190
- feat(T-190): adaptadores estáticos multi-harness con proyección determinista y test fail-closed
- feat(T-189): cierre de tarea T-189
- feat(T-189): hardening determinista de sprint-planning y unificación de régimen Desatendida

### 🐛 Bug Fixes

- fix(review): desambiguar directiva skills.forbidden entre revisor y coder en generate-reviewer-spec.sh
- fix(deliberation): calibración de esfuerzo y timeout en agy revisor Tier 1
- fix(releases): normalización de urls remotas con alias ssh en update-changelog
- fix(sprint): cálculo determinista de TAREA_SIGUIENTE_ID en check-sprint.sh e invariante en planning
- fix(harness): proyección de agent build en adaptadores opencode y desambiguación de placeholders en planning
- fix(planning): discriminación determinista de core vs satélite en check-sprint y salvaguarda en sync.sh
- fix(planning): ventana de decisión A/B en Paso 7 y eliminación de restricción read-only en adaptadores OpenCode

### 📚 Documentación

- docs(sprint): planificar sprint-37
- docs(workflows): formalizar criterios de modelado de carriles DAG y concurrencia multi-agente
- docs(tasks): integración de research scout/SearXNG en task-200 (T-200)
- docs(tasks): integración de research scout/SearXNG en task-199 (T-199)
- docs(tasks): integración de research SearXNG/scout en task-198 (T-198)
- docs(tasks): integración de research scout en task-197 (T-197)
- docs(rules): jerarquía de conocimiento y regla anti-AI-slop (T-196)
- docs(tasks): integración de research scout en task-196 (T-196)
- docs(idea-inbox): propuesta estratégica de gobernanza de contexto, sandboxing, inferencia y estándares web
- docs(sprint-34): cierre formal de sprint-34 y registro de hardening empírico T-189/T-190
- docs(sprint-34): formalización de sprint 34 y contratos de tarea T-189, T-190 y T-191

### 🔧 Mantenimiento

- chore: archive sprint-36 [v1.32.0]
- chore(sprint-36): formalización y sellado de sprint-36 en régimen Desatendido
- chore: archive sprint-35 [v1.31.0]
- chore(sprint-35): formalización y sellado de sprint-35 en régimen Desatendido
- chore: archive sprint-34 [v1.30.0]

### 📦 Otros

- test(control-plane): fix pipefail SIGPIPE al capturar help de check-tooling-updates.sh

## [1.32.0] — sprint-36 — 2026-11-11

### ✨ Features

- feat(skills): skill idea-validator con veredicto de viabilidad 1–10 (T-200)
- feat(skills): skill idea-validator con veredicto de viabilidad 1–10 (T-200)
- feat(security): regla sandbox no-root y skill security-audit (T-199)
- feat(security): regla sandbox no-root y skill security-audit (T-199)
- feat(inference): rol /advisor en routing-policy y proveedores DeepSeek/NIM en FreeLLMAPI (T-198)
- feat(inference): rol /advisor en routing-policy y proveedores DeepSeek/NIM en FreeLLMAPI (T-198)
- feat(tooling): auditoría de tokenomics y skills huérfanas con --context (T-197)
- feat(tooling): auditoría de tokenomics y skills huérfanas con --context (T-197)
- feat(rules): jerarquía de conocimiento y regla anti-AI-slop (T-196)
- feat(secrets): desbloqueo y delimitación de alcance para cloudflare api token (T-195)
- feat(releases): estandarización de changelog, github releases y version universal (T-194)
- feat(satellites): actualización asistida de agent-os con dry-run y plan de impacto (T-193)
- feat(tooling): homologación integral de tooling upstream y detección remota en VPS (T-192)
- feat(T-191): cierre de tarea T-191
- feat(T-191): sonda determinista de automejora en planning con canalización a idea-inbox
- feat(T-190): cierre de tarea T-190
- feat(T-190): adaptadores estáticos multi-harness con proyección determinista y test fail-closed
- feat(T-189): cierre de tarea T-189
- feat(T-189): hardening determinista de sprint-planning y unificación de régimen Desatendida

### 🐛 Bug Fixes

- fix(deliberation): calibración de esfuerzo y timeout en agy revisor Tier 1
- fix(releases): normalización de urls remotas con alias ssh en update-changelog
- fix(sprint): cálculo determinista de TAREA_SIGUIENTE_ID en check-sprint.sh e invariante en planning
- fix(harness): proyección de agent build en adaptadores opencode y desambiguación de placeholders en planning
- fix(planning): discriminación determinista de core vs satélite en check-sprint y salvaguarda en sync.sh
- fix(planning): ventana de decisión A/B en Paso 7 y eliminación de restricción read-only en adaptadores OpenCode

### 📚 Documentación

- docs(tasks): integración de research scout/SearXNG en task-200 (T-200)
- docs(tasks): integración de research scout/SearXNG en task-199 (T-199)
- docs(tasks): integración de research SearXNG/scout en task-198 (T-198)
- docs(tasks): integración de research scout en task-197 (T-197)
- docs(rules): jerarquía de conocimiento y regla anti-AI-slop (T-196)
- docs(tasks): integración de research scout en task-196 (T-196)
- docs(idea-inbox): propuesta estratégica de gobernanza de contexto, sandboxing, inferencia y estándares web
- docs(sprint-34): cierre formal de sprint-34 y registro de hardening empírico T-189/T-190
- docs(sprint-34): formalización de sprint 34 y contratos de tarea T-189, T-190 y T-191

### 🔧 Mantenimiento

- chore(sprint-36): formalización y sellado de sprint-36 en régimen Desatendido
- chore: archive sprint-35 [v1.31.0]
- chore(sprint-35): formalización y sellado de sprint-35 en régimen Desatendido
- chore: archive sprint-34 [v1.30.0]

### 📦 Otros

- test(control-plane): fix pipefail SIGPIPE al capturar help de check-tooling-updates.sh

## [1.31.0] — sprint-35 — 2026-11-11

### ✨ Features

- feat(secrets): desbloqueo y delimitación de alcance para cloudflare api token (T-195)
- feat(releases): estandarización de changelog, github releases y version universal (T-194)
- feat(satellites): actualización asistida de agent-os con dry-run y plan de impacto (T-193)
- feat(tooling): homologación integral de tooling upstream y detección remota en VPS (T-192)

### 🔧 Mantenimiento

- chore(sprint-35): formalización y sellado de sprint-35 en régimen Desatendido

## [1.30.0] — sprint-34 — 2026-11-11

### ✨ Features

- feat(T-191): cierre de tarea T-191
- feat(T-191): sonda determinista de automejora en planning con canalización a idea-inbox
- feat(T-190): cierre de tarea T-190
- feat(T-190): adaptadores estáticos multi-harness con proyección determinista y test fail-closed
- feat(T-189): cierre de tarea T-189
- feat(T-189): hardening determinista de sprint-planning y unificación de régimen Desatendida

### 🐛 Bug Fixes

- fix(sprint): cálculo determinista de TAREA_SIGUIENTE_ID en check-sprint.sh e invariante en planning
- fix(harness): proyección de agent build en adaptadores opencode y desambiguación de placeholders en planning
- fix(planning): discriminación determinista de core vs satélite en check-sprint y salvaguarda en sync.sh
- fix(planning): ventana de decisión A/B en Paso 7 y eliminación de restricción read-only en adaptadores OpenCode

### 📚 Documentación

- docs(sprint-34): cierre formal de sprint-34 y registro de hardening empírico T-189/T-190
- docs(sprint-34): formalización de sprint 34 y contratos de tarea T-189, T-190 y T-191

### 📦 Otros

- test(control-plane): fix pipefail SIGPIPE al capturar help de check-tooling-updates.sh

## [1.29.0] — sprint-33 — 2026-11-10

### ✨ Features

- feat(T-187): cierre de tarea T-187
- feat(skills): formalización de skill ui-critique y registro en manifiesto (T-187)
- feat(T-186): cierre de tarea T-186
- feat(control-plane): cobertura y hardening determinista de rotate-freellmapi-token.sh (T-186)
- feat(T-185): cierre de tarea T-185
- feat(workflows): refinamiento y paridad de session-close.md con Opción D (T-185)
- feat(T-184): cierre de tarea T-184
- feat(satellites): auditoría determinista de integridad y salud de scripts (T-184)
- feat(T-183): cierre de tarea T-183
- feat(ops): estandarizacion de coolify.sh y coolify-admin T-183
- feat(T-188): cierre de tarea T-188
- feat(governance): endurecimiento de flujo desatendido T-188

### 🔧 Mantenimiento

- chore(sprint-33): sellar regimen operativo Opción D y carriles en sprint-33-core
- chore(sprint-33): enmienda al planning con T-188 (endurecimiento del flujo desatendido)
- chore(sprint-33): planificar Sprint 33 (T-183 a T-187) y actualizar roadmap

## [1.28.0] — sprint-32 — 2026-11-10

### ✨ Features

- feat(T-182): remediacion planificada y rotacion FreeLLMAPI en Hermes
- feat(hermes): script determinista de rotacion de token FreeLLMAPI y diagnostico T-182
- feat(T-181): sincronización y automatización de last-sync.md en el cierre de sprint
- feat(core): sincronización y automatización de last-sync.md en el cierre de sprint
- feat(T-180): DeepWiki MCP como fuente secundaria post-scout en tooling-advisor
- feat(skills): formalizar DeepWiki MCP como fuente secundaria post-scout en tooling-advisor
- feat(T-179): soporte declarativo de servidores MCP remotos HTTP/SSE en Fleet
- feat(fleet): soporte declarativo de servidores MCP remotos HTTP/SSE en Fleet
- feat(T-178): cierre de tarea T-178
- feat(T-178): purga definitiva de residuos Bane en fleet y searxng-client y blindaje en check 34
- feat(T-177): cierre de tarea T-177
- feat(workflows): formalizar flujo inteligente de arranque de sprint y encadenamiento Opción D (T-177)
- feat(T-175): saneamiento integral de Bane y unificacion en SearXNG
- feat(T-175): purga de residuos Bane, unificacion en SearXNG y adaptacion del control plane
- feat(T-174): cierre de tarea T-174
- feat(T-174): skill canonica tooling-advisor para prospeccion pasiva de flota
- feat(T-173): cierre de tarea T-173
- feat(T-173): sonda determinista de actualizacion de herramientas multi-registro
- feat(T-176): cierre de tarea T-176
- feat(T-176): informe de diagnostico forense determinista de whatsapp-bridge
- feat(T-172): cierre de tarea T-172
- feat(T-172): matriz de roles y capacidades de CLIs de la flota y perfiles declarativos
- feat(T-171): cierre de tarea T-171
- feat(T-170): cierre de tarea T-170
- feat(T-170): primera integracion real de Nango con Cloudflare DNS en solo lectura
- feat(T-169): cierre de tarea T-169
- feat(T-169): motor de busqueda soberano SearXNG y ensayo fail-closed de Vane
- feat(T-168): cierre de tarea T-168
- feat(T-168): arreglo en vivo de Homepage, ping granular y descubrimiento portable multi-repo
- feat(T-167): cierre de tarea T-167
- feat(T-167): remediacion determinista de compatibilidad en generate-homepage-config.sh y puesta a punto en vivo de homepage dashboard
- feat(T-166): cierre de tarea T-166
- feat(T-166): plantilla de despliegue soberano de nango en vps, despliegue en vivo y runbook de integracion
- feat(T-164): formalizar opcion d como regimen operativo por defecto
- feat(T-164): formalizar opcion d como regimen operativo por defecto
- feat(T-163): cierre de tarea T-163
- feat(T-163): blindaje generalizado de rutas personales y compuerta de higiene en cierre
- feat(T-162): cierre de tarea T-162
- feat(T-162): limites de recursos en docker-compose y plantilla .env.example para bane
- feat(T-161): cierre de tarea T-161
- feat(T-161): diagnostico de flota, runbook de bane y suite de control plane 38/38
- feat(T-160): cierre de tarea T-160
- feat(T-160): workflow deep-research con bifurcacion autonomo bane y manual perplexity
- feat(T-159): cierre de tarea T-159
- feat(T-159): cliente cli determinista para bane con salida stdout y sonda
- feat(T-158): cierre de tarea T-158
- feat(T-158): plantillas docker compose y configuracion de flota de bane con frontera portable
- feat(T-157): cierre de tarea T-157
- feat(T-157): marco del piloto de autonomia opcion d, arnes de compuertas e informe
- feat(T-156): cierre de tarea T-156
- feat(T-156): evaluacion empirica enrutado por dificultad y reporte formal
- feat(T-155): bateria de tests de hueco del revisor dual en check 34
- feat(T-154): cierre de tarea T-154
- feat(T-154): bateria de calibracion y reporte de paridad revisor-vs-rele
- feat(T-153): cierre de tarea T-153
- feat(T-153): guardas de seguridad, aislamiento read-only y certificacion git-limpio para agy
- feat(T-152): cierre de tarea T-152
- feat(T-152): cableado de antigravity cli (agy) como tier 1 en deliberate-plan.sh
- feat(T-151): cierre de tarea T-151
- feat(T-151): trial de liveness del worker de inferencia en deliberacion (LIVENESS_DESCARTADO)
- feat(T-150): cierre de tarea T-150
- feat(T-150): fallback determinista de mensaje de commit en close-task.sh en ramas no-feat
- feat(T-149): cierre de tarea
- feat(T-149): gate mecanico fail-closed de skills declaradas en plan
- feat(T-148): cierre de tarea
- feat(T-147): cierre de tarea
- feat(governance): formalizacion del flujo de dos niveles y compuertas desacopladas (T-147)
- feat(T-146): cierre de tarea
- feat(orchestrator): cierre de sprint en invocación única concatenada y determinista (T-146)
- feat(T-145): cierre de tarea
- feat(T-144): cierre de tarea
- feat(orchestrator): estabilidad de terminales, censo worker-list y recoleccion de basura (T-144)
- feat(T-143): cierre de tarea
- feat(orchestrator): aislamiento concurrente de variables y archivos de contexto (T-143)
- feat(T-142): cierre de tarea
- feat(lib): adaptador reactivo Orca ADE con matching de dispatch y acuse FIFO (T-142)
- feat(benchmarks): arnés determinista de calibración concurrente y telemetría de gate (T-141)
- feat(T-138): cierre de tarea
- feat(T-137): cierre de tarea
- feat(deliberate): actualizar cabecera y ayuda de deliberate-plan.sh con precedencia y timeout 60s (T-137)
- feat(T-136): cierre de tarea
- feat(tests): Check 37 certificacion E2E revisor ejecutor y denominador 36->37
- feat(T-135): cierre de tarea
- feat(deliberate): timeout Orca a 60s, robustez en extracción JSON de terminal y peor caso ~66s
- feat(orchestration): refactor jerarquico de deliberate-plan.sh con orca prioritario (T-135)
- feat(T-134): cierre de tarea
- feat(orchestration): emision de skills.forbidden en seccion 1 de generate-reviewer-spec.sh (T-134)
- feat(orchestration): generador determinista lib/generate-reviewer-spec.sh desde perfiles SSOT (T-134)
- feat(T-133): cierre de tarea
- feat(orchestration): cliente unificado lib/orca-client.sh y resolucion portable (T-133)
- feat(T-132): cierre de tarea
- feat(design-digest): resolucion de research archivado en compuerta scout e historico (T-132)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(T-129): cierre de tarea
- feat(planning): compuerta estricta scout-first y verificacion en design-digest (T-129)
- feat(T-128): cierre de tarea
- feat(worktree-merge): puente de rescate de deliberacion previo al desmontaje de worktree (T-128)
- feat(T-127): cierre de tarea
- feat(tests): extender suite con Check 35 y actualizar denominador 34->35 (T-127)
- feat(T-126): cierre de tarea
- feat(orchestration): integrar bucle de deliberacion en worktree-dispatch y parallel-orchestration (T-126)
- feat(T-125): cierre de tarea
- feat(profiles): formalizar contratos de handover y deliberación en perfiles declarativos (T-125)
- feat(T-124): cierre de tarea
- feat(deliberation): persistencia nombrada deliberation-TASK_ID para handover multi-sesión (T-124)
- feat(T-123): cierre de tarea
- feat(hardening): robustecer derivación de claves, higiene AGENTS.md/gitignore y sonda fleet-doctor (T-123)
- feat(T-122): cierre de tarea
- feat(tests): implementar check 34 y actualizar denominador a 34 en suite (T-122)
- feat(T-121): cierre de tarea
- feat(digest): implementar design-digest.sh integrado en close-task (T-121)
- feat(T-120): cierre de tarea
- feat(workflow): integrar deliberación autónoma y executive design digest en session-start (T-120)
- feat(T-119): cierre de tarea
- feat(deliberation): implementar motor determinista deliberate-plan.sh (T-119)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)

### 🐛 Bug Fixes

- fix(tests): admitir reportes de sprint archivados en check 34 de control plane
- fix(check-tooling-updates): anadir glances como herramienta PyPI real al catalogo
- fix(digest): sanear enlace relativo en T-159 y blindar rutas absolutas en design-digest.sh
- fix(audit-repo): correccion de literal changelog.md en propuesta y test de regresion (T-148)
- fix(tests): corregir locale en grep de Fase 2, purgar residuo del indice y sincronizar cabecera (T-127)
- fix(tests): hacer autocontenida la prueba de redacción en check 34 vía catálogo fixture (T-122)
- fix: revertear IPs reales de Tailscale (frontera portable, check 22)
- fix: actualizar IPs y descripciones del equipo
- fix(hygiene): no afirmar limpio sin repo y escanear untracked (T-116)
- fix(hygiene): no afirmar 'limpio' sin repo y escanear untracked (T-116)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)

### 📚 Documentación

- docs(hermes): evidencia de rotacion FreeLLMAPI liveness e Infisical T-182
- docs(roadmap): actualizar cierre de Sprint 31 formalizado en v1.27.0
- docs(runbooks): registrar remediacion de incidente HTTP 401 en Hermes y reversion a OmniRoute
- docs(sprint-31): explicitar puerto :3000 como ejemplo en T-176 y actas de planning
- docs(idea-inbox): capturar idea DeepWiki como complemento de scout.sh
- docs(T-170): registrar declaraciones de gobernanza y reconciliar ruta canonica de nango
- docs(T-171): registrar evidencia empirica del re-ensayo de Vane y resolucion fail-closed
- docs(inbox): registrar idea tooling-advisor roles y capacidades
- docs(T-168): certificar pase visual de usuario y sanitizar ruta de volumen
- docs(inbox): registrar idea de ejecucion autonoma sobre trabajo real
- docs(pilot): registrar telemetria e intervencion por aborto de T-160
- docs(pilot): registrar telemetria de T-159 en informe de autonomia
- docs(pilot): registrar telemetria de T-158 en informe de autonomia
- docs(T-153): documentar uso, limites y advertencia de seguridad de AGY_ALLOW_DIRTY
- docs(T-145): precisiones de causalidad, trafico cli medido y reapertura formal
- docs(orchestrator): informe final y dictamen no-go del piloto paralelo (T-145)
- docs(T-144): marcar criterios completados con evidencia en task-144.md
- docs(tasks): precisar honestidad en criterios de deliberación y medición de T-142
- docs(orchestrator): cerrar tarea T-141 pre-flight del gate y batería de calibración concurrente
- docs(orchestrator): cerrar tarea T-140 informe de observación del ciclo
- docs(orchestrator): informe de observación del ciclo con criterio de paso al paralelo (T-140)
- docs(orchestrator): cerrar tarea T-139 verificación recolector eventos Orca
- docs(orchestrator): verificar empíricamente recolector de eventos Orca en host (T-139)
- docs(orchestration): delta T-138 alineacion whitelist orca-client, evidencia help y deduplicacion
- docs(orchestration): documentacion canónica del ciclo de vida Orca y decisión de backlog (T-138)
- docs(inbox): registrar idea de front-door, orca y kb soberana
- docs(orchestration): documentacion de semantica de rondas y evaluacion estatica (T-135)
- docs(sprint-22): registrar captura de videos e incorporar ajustes obligatorios de research
- docs(sprint-22): propuesta de planning, contratos y research scout
- docs(sprint-21): registro de research scout y alternativas de arquitectura multi-agente
- docs(sprint-21): plan de sprint y contratos T-124..T-127 (arquitectura multi-agente)
- docs(task): registrar contrato T-123 y ampliar Sprint 20 (4/5)
- docs(task): registrar contrato T-122 (Check 34 suite deliberación y digests)
- docs(task): registrar contrato T-121 (generador de digest de diseño en close-task)
- docs(task): registrar contrato T-120 (workflow session-start con deliberación)
- docs(planning): preparar sprint 20 y contrato T-119 (deliberación autónoma)
- docs(inbox): capturar idea Bane (deep research self-hosted) para evaluación
- docs(sprint-19): ampliar con pack de secretos (T-117, T-118) y decisiones de T-116/T-115
- docs(sprint-19): planning — tema versiones, 3 ideas archivadas, contratos T-113..T-116

### 🔧 Mantenimiento

- chore(sprint-32): sellar regimen Opcion D y orden de carriles
- chore(sprint-32): sellar regimen operativo Opcion D y orden de carriles
- chore(sprint-32): planificar Sprint 32 (T-178 a T-182) y archivar idea DeepWiki
- chore(task): crear contrato de tarea T-177
- chore: archive sprint-31-core [v1.27.0]
- chore(sprint-31): formalizar planning, research scout y contratos de tareas T-172 a T-176
- chore: archive sprint-30-core [v1.26.0]
- chore(T-165): cierre formal de tarea descartada tras resolucion de motor
- chore(sprint-30): enmienda de tarea T-171 (re-ensayo de Vane) y ampliacion de periodo hasta 2026-11-19
- chore(sprint-30): enmienda de tareas T-168 a T-170 y ampliacion de periodo
- chore(sprint-30): enmienda de reorden macro (T-166 -> T-167 -> T-165 pausada)
- chore(sprint-30): incorporar enmienda vinculante de planning del rele (T-165, T-166, T-167)
- chore(sprint-30): planificacion de sprint 30 (T-165 a T-167)
- chore: archive sprint-29-core [v1.25.0]
- chore(sprint-29): incorporar precisiones vinculantes del rele (T-162 memoria <250M y T-164 regla pre-merge)
- chore(sprint-29): planificacion de sprint 29 (T-162 a T-164)
- chore: archive sprint-28-core [v1.24.0]
- chore(T-155): cierre de tarea T-155
- chore(sprint-28): enmienda de planning con piloto opcion D y mini-sprint bane (T-155 a T-161)
- chore(sprint-28): planificacion de sprint 28 (T-155 a T-157)
- chore: archive sprint-27-core [v1.23.0]
- chore(T-151): marcar autorizacion de cierre y merge por el rele
- chore(sprint-27): planificacion de sprint 27 (T-151 a T-154)
- chore: archive sprint-26-core [v1.22.0]
- chore(sprint-26): enmienda de planning con T-149 y T-150
- chore(sprint-26): triage del inbox de planning, adopcion de T-148 y archivado de capturas
- chore(sprint-26): enmienda al planning con contrato T-147 y disposicion de candidatas
- chore(sprint-26): planificacion inicial y contrato de gobernanza T-146
- chore: archive sprint-25-core [v1.21.0]
- chore(sprint-25): planificacion formal de despacho paralelo controlado y piloto del gate de t-140
- chore: archive sprint-24-core [v1.20.0]
- chore(sprint-24): planificacion formal de deliberacion en produccion y ciclo de vida orca
- chore: archive sprint-23-core [v1.19.0]
- chore(sprint-23): planificacion formal de revisor ejecutor con orca ade
- chore: archive sprint-22-core [v1.18.0]
- chore: archive sprint-21 [v1.17.0]
- chore: archive sprint-20 [v1.16.0]
- chore: archive sprint-19 [v1.15.0]
- chore: archive sprint-19-core

### 📦 Otros

- docs archivados

## [1.27.0] — sprint-31 — 2026-11-10

### ✨ Features

- feat(T-175): saneamiento integral de Bane, migración a SearXNG y adaptación de suite de control plane (38/38)
- feat(T-174): skill canónica tooling-advisor para prospección pasiva de flota y propuestas a idea-inbox
- feat(T-173): sonda determinista CLI de actualización de herramientas multi-registro (check-tooling-updates.sh)
- feat(T-176): informe de diagnóstico forense determinista de whatsapp-bridge en nodo de inferencia
- feat(T-172): matriz de roles y capacidades de CLIs de la flota (OpenCode 2, Claude Code, Aider, Hermes, Antigravity) y perfiles declarativos

### 🐛 Bug Fixes

- fix(check-tooling-updates): añadir glances como herramienta PyPI real al catálogo

### 📚 Documentación

- docs(sprint-31): explicitar puerto :3000 como ejemplo en T-176 y actas de planning
- docs(idea-inbox): capturar idea DeepWiki como complemento de scout.sh (comprensión profunda)

### 🔧 Mantenimiento

- chore(sprint-31): formalizar planning, research scout y contratos de tareas T-172 a T-176

## [1.26.0] — sprint-30 — 2026-11-07

### ✨ Features

- feat(T-171): cierre de tarea T-171
- feat(T-170): cierre de tarea T-170
- feat(T-170): primera integracion real de Nango con Cloudflare DNS en solo lectura
- feat(T-169): cierre de tarea T-169
- feat(T-169): motor de busqueda soberano SearXNG y ensayo fail-closed de Vane
- feat(T-168): cierre de tarea T-168
- feat(T-168): arreglo en vivo de Homepage, ping granular y descubrimiento portable multi-repo
- feat(T-167): cierre de tarea T-167
- feat(T-167): remediacion determinista de compatibilidad en generate-homepage-config.sh y puesta a punto en vivo de homepage dashboard
- feat(T-166): cierre de tarea T-166
- feat(T-166): plantilla de despliegue soberano de nango en vps, despliegue en vivo y runbook de integracion
- feat(T-164): formalizar opcion d como regimen operativo por defecto
- feat(T-164): formalizar opcion d como regimen operativo por defecto
- feat(T-163): cierre de tarea T-163
- feat(T-163): blindaje generalizado de rutas personales y compuerta de higiene en cierre
- feat(T-162): cierre de tarea T-162
- feat(T-162): limites de recursos en docker-compose y plantilla .env.example para bane
- feat(T-161): cierre de tarea T-161
- feat(T-161): diagnostico de flota, runbook de bane y suite de control plane 38/38
- feat(T-160): cierre de tarea T-160
- feat(T-160): workflow deep-research con bifurcacion autonomo bane y manual perplexity
- feat(T-159): cierre de tarea T-159
- feat(T-159): cliente cli determinista para bane con salida stdout y sonda
- feat(T-158): cierre de tarea T-158
- feat(T-158): plantillas docker compose y configuracion de flota de bane con frontera portable
- feat(T-157): cierre de tarea T-157
- feat(T-157): marco del piloto de autonomia opcion d, arnes de compuertas e informe
- feat(T-156): cierre de tarea T-156
- feat(T-156): evaluacion empirica enrutado por dificultad y reporte formal
- feat(T-155): bateria de tests de hueco del revisor dual en check 34
- feat(T-154): cierre de tarea T-154
- feat(T-154): bateria de calibracion y reporte de paridad revisor-vs-rele
- feat(T-153): cierre de tarea T-153
- feat(T-153): guardas de seguridad, aislamiento read-only y certificacion git-limpio para agy
- feat(T-152): cierre de tarea T-152
- feat(T-152): cableado de antigravity cli (agy) como tier 1 en deliberate-plan.sh
- feat(T-151): cierre de tarea T-151
- feat(T-151): trial de liveness del worker de inferencia en deliberacion (LIVENESS_DESCARTADO)
- feat(T-150): cierre de tarea T-150
- feat(T-150): fallback determinista de mensaje de commit en close-task.sh en ramas no-feat
- feat(T-149): cierre de tarea
- feat(T-149): gate mecanico fail-closed de skills declaradas en plan
- feat(T-148): cierre de tarea
- feat(T-147): cierre de tarea
- feat(governance): formalizacion del flujo de dos niveles y compuertas desacopladas (T-147)
- feat(T-146): cierre de tarea
- feat(orchestrator): cierre de sprint en invocación única concatenada y determinista (T-146)
- feat(T-145): cierre de tarea
- feat(T-144): cierre de tarea
- feat(orchestrator): estabilidad de terminales, censo worker-list y recoleccion de basura (T-144)
- feat(T-143): cierre de tarea
- feat(orchestrator): aislamiento concurrente de variables y archivos de contexto (T-143)
- feat(T-142): cierre de tarea
- feat(lib): adaptador reactivo Orca ADE con matching de dispatch y acuse FIFO (T-142)
- feat(benchmarks): arnés determinista de calibración concurrente y telemetría de gate (T-141)
- feat(T-138): cierre de tarea
- feat(T-137): cierre de tarea
- feat(deliberate): actualizar cabecera y ayuda de deliberate-plan.sh con precedencia y timeout 60s (T-137)
- feat(T-136): cierre de tarea
- feat(tests): Check 37 certificacion E2E revisor ejecutor y denominador 36->37
- feat(T-135): cierre de tarea
- feat(deliberate): timeout Orca a 60s, robustez en extracción JSON de terminal y peor caso ~66s
- feat(orchestration): refactor jerarquico de deliberate-plan.sh con orca prioritario (T-135)
- feat(T-134): cierre de tarea
- feat(orchestration): emision de skills.forbidden en seccion 1 de generate-reviewer-spec.sh (T-134)
- feat(orchestration): generador determinista lib/generate-reviewer-spec.sh desde perfiles SSOT (T-134)
- feat(T-133): cierre de tarea
- feat(orchestration): cliente unificado lib/orca-client.sh y resolucion portable (T-133)
- feat(T-132): cierre de tarea
- feat(design-digest): resolucion de research archivado en compuerta scout e historico (T-132)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(T-129): cierre de tarea
- feat(planning): compuerta estricta scout-first y verificacion en design-digest (T-129)
- feat(T-128): cierre de tarea
- feat(worktree-merge): puente de rescate de deliberacion previo al desmontaje de worktree (T-128)
- feat(T-127): cierre de tarea
- feat(tests): extender suite con Check 35 y actualizar denominador 34->35 (T-127)
- feat(T-126): cierre de tarea
- feat(orchestration): integrar bucle de deliberacion en worktree-dispatch y parallel-orchestration (T-126)
- feat(T-125): cierre de tarea
- feat(profiles): formalizar contratos de handover y deliberación en perfiles declarativos (T-125)
- feat(T-124): cierre de tarea
- feat(deliberation): persistencia nombrada deliberation-TASK_ID para handover multi-sesión (T-124)
- feat(T-123): cierre de tarea
- feat(hardening): robustecer derivación de claves, higiene AGENTS.md/gitignore y sonda fleet-doctor (T-123)
- feat(T-122): cierre de tarea
- feat(tests): implementar check 34 y actualizar denominador a 34 en suite (T-122)
- feat(T-121): cierre de tarea
- feat(digest): implementar design-digest.sh integrado en close-task (T-121)
- feat(T-120): cierre de tarea
- feat(workflow): integrar deliberación autónoma y executive design digest en session-start (T-120)
- feat(T-119): cierre de tarea
- feat(deliberation): implementar motor determinista deliberate-plan.sh (T-119)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)

### 🐛 Bug Fixes

- fix(digest): sanear enlace relativo en T-159 y blindar rutas absolutas en design-digest.sh
- fix(audit-repo): correccion de literal changelog.md en propuesta y test de regresion (T-148)
- fix(tests): corregir locale en grep de Fase 2, purgar residuo del indice y sincronizar cabecera (T-127)
- fix(tests): hacer autocontenida la prueba de redacción en check 34 vía catálogo fixture (T-122)
- fix: revertear IPs reales de Tailscale (frontera portable, check 22)
- fix: actualizar IPs y descripciones del equipo
- fix(hygiene): no afirmar limpio sin repo y escanear untracked (T-116)
- fix(hygiene): no afirmar 'limpio' sin repo y escanear untracked (T-116)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)

### 📚 Documentación

- docs(T-171): registrar evidencia empirica del re-ensayo de Vane y resolucion fail-closed
- docs(inbox): registrar idea tooling-advisor roles y capacidades
- docs(T-168): certificar pase visual de usuario y sanitizar ruta de volumen
- docs(inbox): registrar idea de ejecucion autonoma sobre trabajo real
- docs(pilot): registrar telemetria e intervencion por aborto de T-160
- docs(pilot): registrar telemetria de T-159 en informe de autonomia
- docs(pilot): registrar telemetria de T-158 en informe de autonomia
- docs(T-153): documentar uso, limites y advertencia de seguridad de AGY_ALLOW_DIRTY
- docs(T-145): precisiones de causalidad, trafico cli medido y reapertura formal
- docs(orchestrator): informe final y dictamen no-go del piloto paralelo (T-145)
- docs(T-144): marcar criterios completados con evidencia en task-144.md
- docs(tasks): precisar honestidad en criterios de deliberación y medición de T-142
- docs(orchestrator): cerrar tarea T-141 pre-flight del gate y batería de calibración concurrente
- docs(orchestrator): cerrar tarea T-140 informe de observación del ciclo
- docs(orchestrator): informe de observación del ciclo con criterio de paso al paralelo (T-140)
- docs(orchestrator): cerrar tarea T-139 verificación recolector eventos Orca
- docs(orchestrator): verificar empíricamente recolector de eventos Orca en host (T-139)
- docs(orchestration): delta T-138 alineacion whitelist orca-client, evidencia help y deduplicacion
- docs(orchestration): documentacion canónica del ciclo de vida Orca y decisión de backlog (T-138)
- docs(inbox): registrar idea de front-door, orca y kb soberana
- docs(orchestration): documentacion de semantica de rondas y evaluacion estatica (T-135)
- docs(sprint-22): registrar captura de videos e incorporar ajustes obligatorios de research
- docs(sprint-22): propuesta de planning, contratos y research scout
- docs(sprint-21): registro de research scout y alternativas de arquitectura multi-agente
- docs(sprint-21): plan de sprint y contratos T-124..T-127 (arquitectura multi-agente)
- docs(task): registrar contrato T-123 y ampliar Sprint 20 (4/5)
- docs(task): registrar contrato T-122 (Check 34 suite deliberación y digests)
- docs(task): registrar contrato T-121 (generador de digest de diseño en close-task)
- docs(task): registrar contrato T-120 (workflow session-start con deliberación)
- docs(planning): preparar sprint 20 y contrato T-119 (deliberación autónoma)
- docs(inbox): capturar idea Bane (deep research self-hosted) para evaluación
- docs(sprint-19): ampliar con pack de secretos (T-117, T-118) y decisiones de T-116/T-115
- docs(sprint-19): planning — tema versiones, 3 ideas archivadas, contratos T-113..T-116

### 🔧 Mantenimiento

- chore(T-165): cierre formal de tarea descartada tras resolucion de motor
- chore(sprint-30): enmienda de tarea T-171 (re-ensayo de Vane) y ampliacion de periodo hasta 2026-11-19
- chore(sprint-30): enmienda de tareas T-168 a T-170 y ampliacion de periodo
- chore(sprint-30): enmienda de reorden macro (T-166 -> T-167 -> T-165 pausada)
- chore(sprint-30): incorporar enmienda vinculante de planning del rele (T-165, T-166, T-167)
- chore(sprint-30): planificacion de sprint 30 (T-165 a T-167)
- chore: archive sprint-29-core [v1.25.0]
- chore(sprint-29): incorporar precisiones vinculantes del rele (T-162 memoria <250M y T-164 regla pre-merge)
- chore(sprint-29): planificacion de sprint 29 (T-162 a T-164)
- chore: archive sprint-28-core [v1.24.0]
- chore(T-155): cierre de tarea T-155
- chore(sprint-28): enmienda de planning con piloto opcion D y mini-sprint bane (T-155 a T-161)
- chore(sprint-28): planificacion de sprint 28 (T-155 a T-157)
- chore: archive sprint-27-core [v1.23.0]
- chore(T-151): marcar autorizacion de cierre y merge por el rele
- chore(sprint-27): planificacion de sprint 27 (T-151 a T-154)
- chore: archive sprint-26-core [v1.22.0]
- chore(sprint-26): enmienda de planning con T-149 y T-150
- chore(sprint-26): triage del inbox de planning, adopcion de T-148 y archivado de capturas
- chore(sprint-26): enmienda al planning con contrato T-147 y disposicion de candidatas
- chore(sprint-26): planificacion inicial y contrato de gobernanza T-146
- chore: archive sprint-25-core [v1.21.0]
- chore(sprint-25): planificacion formal de despacho paralelo controlado y piloto del gate de t-140
- chore: archive sprint-24-core [v1.20.0]
- chore(sprint-24): planificacion formal de deliberacion en produccion y ciclo de vida orca
- chore: archive sprint-23-core [v1.19.0]
- chore(sprint-23): planificacion formal de revisor ejecutor con orca ade
- chore: archive sprint-22-core [v1.18.0]
- chore: archive sprint-21 [v1.17.0]
- chore: archive sprint-20 [v1.16.0]
- chore: archive sprint-19 [v1.15.0]
- chore: archive sprint-19-core

## [1.25.0] — sprint-29 — 2026-11-02

### ✨ Features

- feat(T-164): formalizar opcion d como regimen operativo por defecto
- feat(T-164): formalizar opcion d como regimen operativo por defecto
- feat(T-163): cierre de tarea T-163
- feat(T-163): blindaje generalizado de rutas personales y compuerta de higiene en cierre
- feat(T-162): cierre de tarea T-162
- feat(T-162): limites de recursos en docker-compose y plantilla .env.example para bane
- feat(T-161): cierre de tarea T-161
- feat(T-161): diagnostico de flota, runbook de bane y suite de control plane 38/38
- feat(T-160): cierre de tarea T-160
- feat(T-160): workflow deep-research con bifurcacion autonomo bane y manual perplexity
- feat(T-159): cierre de tarea T-159
- feat(T-159): cliente cli determinista para bane con salida stdout y sonda
- feat(T-158): cierre de tarea T-158
- feat(T-158): plantillas docker compose y configuracion de flota de bane con frontera portable
- feat(T-157): cierre de tarea T-157
- feat(T-157): marco del piloto de autonomia opcion d, arnes de compuertas e informe
- feat(T-156): cierre de tarea T-156
- feat(T-156): evaluacion empirica enrutado por dificultad y reporte formal
- feat(T-155): bateria de tests de hueco del revisor dual en check 34
- feat(T-154): cierre de tarea T-154
- feat(T-154): bateria de calibracion y reporte de paridad revisor-vs-rele
- feat(T-153): cierre de tarea T-153
- feat(T-153): guardas de seguridad, aislamiento read-only y certificacion git-limpio para agy
- feat(T-152): cierre de tarea T-152
- feat(T-152): cableado de antigravity cli (agy) como tier 1 en deliberate-plan.sh
- feat(T-151): cierre de tarea T-151
- feat(T-151): trial de liveness del worker de inferencia en deliberacion (LIVENESS_DESCARTADO)
- feat(T-150): cierre de tarea T-150
- feat(T-150): fallback determinista de mensaje de commit en close-task.sh en ramas no-feat
- feat(T-149): cierre de tarea
- feat(T-149): gate mecanico fail-closed de skills declaradas en plan
- feat(T-148): cierre de tarea
- feat(T-147): cierre de tarea
- feat(governance): formalizacion del flujo de dos niveles y compuertas desacopladas (T-147)
- feat(T-146): cierre de tarea
- feat(orchestrator): cierre de sprint en invocación única concatenada y determinista (T-146)
- feat(T-145): cierre de tarea
- feat(T-144): cierre de tarea
- feat(orchestrator): estabilidad de terminales, censo worker-list y recoleccion de basura (T-144)
- feat(T-143): cierre de tarea
- feat(orchestrator): aislamiento concurrente de variables y archivos de contexto (T-143)
- feat(T-142): cierre de tarea
- feat(lib): adaptador reactivo Orca ADE con matching de dispatch y acuse FIFO (T-142)
- feat(benchmarks): arnés determinista de calibración concurrente y telemetría de gate (T-141)
- feat(T-138): cierre de tarea
- feat(T-137): cierre de tarea
- feat(deliberate): actualizar cabecera y ayuda de deliberate-plan.sh con precedencia y timeout 60s (T-137)
- feat(T-136): cierre de tarea
- feat(tests): Check 37 certificacion E2E revisor ejecutor y denominador 36->37
- feat(T-135): cierre de tarea
- feat(deliberate): timeout Orca a 60s, robustez en extracción JSON de terminal y peor caso ~66s
- feat(orchestration): refactor jerarquico de deliberate-plan.sh con orca prioritario (T-135)
- feat(T-134): cierre de tarea
- feat(orchestration): emision de skills.forbidden en seccion 1 de generate-reviewer-spec.sh (T-134)
- feat(orchestration): generador determinista lib/generate-reviewer-spec.sh desde perfiles SSOT (T-134)
- feat(T-133): cierre de tarea
- feat(orchestration): cliente unificado lib/orca-client.sh y resolucion portable (T-133)
- feat(T-132): cierre de tarea
- feat(design-digest): resolucion de research archivado en compuerta scout e historico (T-132)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(T-129): cierre de tarea
- feat(planning): compuerta estricta scout-first y verificacion en design-digest (T-129)
- feat(T-128): cierre de tarea
- feat(worktree-merge): puente de rescate de deliberacion previo al desmontaje de worktree (T-128)
- feat(T-127): cierre de tarea
- feat(tests): extender suite con Check 35 y actualizar denominador 34->35 (T-127)
- feat(T-126): cierre de tarea
- feat(orchestration): integrar bucle de deliberacion en worktree-dispatch y parallel-orchestration (T-126)
- feat(T-125): cierre de tarea
- feat(profiles): formalizar contratos de handover y deliberación en perfiles declarativos (T-125)
- feat(T-124): cierre de tarea
- feat(deliberation): persistencia nombrada deliberation-TASK_ID para handover multi-sesión (T-124)
- feat(T-123): cierre de tarea
- feat(hardening): robustecer derivación de claves, higiene AGENTS.md/gitignore y sonda fleet-doctor (T-123)
- feat(T-122): cierre de tarea
- feat(tests): implementar check 34 y actualizar denominador a 34 en suite (T-122)
- feat(T-121): cierre de tarea
- feat(digest): implementar design-digest.sh integrado en close-task (T-121)
- feat(T-120): cierre de tarea
- feat(workflow): integrar deliberación autónoma y executive design digest en session-start (T-120)
- feat(T-119): cierre de tarea
- feat(deliberation): implementar motor determinista deliberate-plan.sh (T-119)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)

### 🐛 Bug Fixes

- fix(digest): sanear enlace relativo en T-159 y blindar rutas absolutas en design-digest.sh
- fix(audit-repo): correccion de literal changelog.md en propuesta y test de regresion (T-148)
- fix(tests): corregir locale en grep de Fase 2, purgar residuo del indice y sincronizar cabecera (T-127)
- fix(tests): hacer autocontenida la prueba de redacción en check 34 vía catálogo fixture (T-122)
- fix: revertear IPs reales de Tailscale (frontera portable, check 22)
- fix: actualizar IPs y descripciones del equipo
- fix(hygiene): no afirmar limpio sin repo y escanear untracked (T-116)
- fix(hygiene): no afirmar 'limpio' sin repo y escanear untracked (T-116)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)

### 📚 Documentación

- docs(pilot): registrar telemetria e intervencion por aborto de T-160
- docs(pilot): registrar telemetria de T-159 en informe de autonomia
- docs(pilot): registrar telemetria de T-158 en informe de autonomia
- docs(T-153): documentar uso, limites y advertencia de seguridad de AGY_ALLOW_DIRTY
- docs(T-145): precisiones de causalidad, trafico cli medido y reapertura formal
- docs(orchestrator): informe final y dictamen no-go del piloto paralelo (T-145)
- docs(T-144): marcar criterios completados con evidencia en task-144.md
- docs(tasks): precisar honestidad en criterios de deliberación y medición de T-142
- docs(orchestrator): cerrar tarea T-141 pre-flight del gate y batería de calibración concurrente
- docs(orchestrator): cerrar tarea T-140 informe de observación del ciclo
- docs(orchestrator): informe de observación del ciclo con criterio de paso al paralelo (T-140)
- docs(orchestrator): cerrar tarea T-139 verificación recolector eventos Orca
- docs(orchestrator): verificar empíricamente recolector de eventos Orca en host (T-139)
- docs(orchestration): delta T-138 alineacion whitelist orca-client, evidencia help y deduplicacion
- docs(orchestration): documentacion canónica del ciclo de vida Orca y decisión de backlog (T-138)
- docs(inbox): registrar idea de front-door, orca y kb soberana
- docs(orchestration): documentacion de semantica de rondas y evaluacion estatica (T-135)
- docs(sprint-22): registrar captura de videos e incorporar ajustes obligatorios de research
- docs(sprint-22): propuesta de planning, contratos y research scout
- docs(sprint-21): registro de research scout y alternativas de arquitectura multi-agente
- docs(sprint-21): plan de sprint y contratos T-124..T-127 (arquitectura multi-agente)
- docs(task): registrar contrato T-123 y ampliar Sprint 20 (4/5)
- docs(task): registrar contrato T-122 (Check 34 suite deliberación y digests)
- docs(task): registrar contrato T-121 (generador de digest de diseño en close-task)
- docs(task): registrar contrato T-120 (workflow session-start con deliberación)
- docs(planning): preparar sprint 20 y contrato T-119 (deliberación autónoma)
- docs(inbox): capturar idea Bane (deep research self-hosted) para evaluación
- docs(sprint-19): ampliar con pack de secretos (T-117, T-118) y decisiones de T-116/T-115
- docs(sprint-19): planning — tema versiones, 3 ideas archivadas, contratos T-113..T-116

### 🔧 Mantenimiento

- chore(sprint-29): incorporar precisiones vinculantes del rele (T-162 memoria <250M y T-164 regla pre-merge)
- chore(sprint-29): planificacion de sprint 29 (T-162 a T-164)
- chore: archive sprint-28-core [v1.24.0]
- chore(T-155): cierre de tarea T-155
- chore(sprint-28): enmienda de planning con piloto opcion D y mini-sprint bane (T-155 a T-161)
- chore(sprint-28): planificacion de sprint 28 (T-155 a T-157)
- chore: archive sprint-27-core [v1.23.0]
- chore(T-151): marcar autorizacion de cierre y merge por el rele
- chore(sprint-27): planificacion de sprint 27 (T-151 a T-154)
- chore: archive sprint-26-core [v1.22.0]
- chore(sprint-26): enmienda de planning con T-149 y T-150
- chore(sprint-26): triage del inbox de planning, adopcion de T-148 y archivado de capturas
- chore(sprint-26): enmienda al planning con contrato T-147 y disposicion de candidatas
- chore(sprint-26): planificacion inicial y contrato de gobernanza T-146
- chore: archive sprint-25-core [v1.21.0]
- chore(sprint-25): planificacion formal de despacho paralelo controlado y piloto del gate de t-140
- chore: archive sprint-24-core [v1.20.0]
- chore(sprint-24): planificacion formal de deliberacion en produccion y ciclo de vida orca
- chore: archive sprint-23-core [v1.19.0]
- chore(sprint-23): planificacion formal de revisor ejecutor con orca ade
- chore: archive sprint-22-core [v1.18.0]
- chore: archive sprint-21 [v1.17.0]
- chore: archive sprint-20 [v1.16.0]
- chore: archive sprint-19 [v1.15.0]
- chore: archive sprint-19-core

## [1.24.0] — sprint-28 — 2026-11-02

### ✨ Features

- feat(T-161): cierre de tarea T-161
- feat(T-161): diagnostico de flota, runbook de bane y suite de control plane 38/38
- feat(T-160): cierre de tarea T-160
- feat(T-160): workflow deep-research con bifurcacion autonomo bane y manual perplexity
- feat(T-159): cierre de tarea T-159
- feat(T-159): cliente cli determinista para bane con salida stdout y sonda
- feat(T-158): cierre de tarea T-158
- feat(T-158): plantillas docker compose y configuracion de flota de bane con frontera portable
- feat(T-157): cierre de tarea T-157
- feat(T-157): marco del piloto de autonomia opcion d, arnes de compuertas e informe
- feat(T-156): cierre de tarea T-156
- feat(T-156): evaluacion empirica enrutado por dificultad y reporte formal
- feat(T-155): bateria de tests de hueco del revisor dual en check 34
- feat(T-154): cierre de tarea T-154
- feat(T-154): bateria de calibracion y reporte de paridad revisor-vs-rele
- feat(T-153): cierre de tarea T-153
- feat(T-153): guardas de seguridad, aislamiento read-only y certificacion git-limpio para agy
- feat(T-152): cierre de tarea T-152
- feat(T-152): cableado de antigravity cli (agy) como tier 1 en deliberate-plan.sh
- feat(T-151): cierre de tarea T-151
- feat(T-151): trial de liveness del worker de inferencia en deliberacion (LIVENESS_DESCARTADO)
- feat(T-150): cierre de tarea T-150
- feat(T-150): fallback determinista de mensaje de commit en close-task.sh en ramas no-feat
- feat(T-149): cierre de tarea
- feat(T-149): gate mecanico fail-closed de skills declaradas en plan
- feat(T-148): cierre de tarea
- feat(T-147): cierre de tarea
- feat(governance): formalizacion del flujo de dos niveles y compuertas desacopladas (T-147)
- feat(T-146): cierre de tarea
- feat(orchestrator): cierre de sprint en invocación única concatenada y determinista (T-146)
- feat(T-145): cierre de tarea
- feat(T-144): cierre de tarea
- feat(orchestrator): estabilidad de terminales, censo worker-list y recoleccion de basura (T-144)
- feat(T-143): cierre de tarea
- feat(orchestrator): aislamiento concurrente de variables y archivos de contexto (T-143)
- feat(T-142): cierre de tarea
- feat(lib): adaptador reactivo Orca ADE con matching de dispatch y acuse FIFO (T-142)
- feat(benchmarks): arnés determinista de calibración concurrente y telemetría de gate (T-141)
- feat(T-138): cierre de tarea
- feat(T-137): cierre de tarea
- feat(deliberate): actualizar cabecera y ayuda de deliberate-plan.sh con precedencia y timeout 60s (T-137)
- feat(T-136): cierre de tarea
- feat(tests): Check 37 certificacion E2E revisor ejecutor y denominador 36->37
- feat(T-135): cierre de tarea
- feat(deliberate): timeout Orca a 60s, robustez en extracción JSON de terminal y peor caso ~66s
- feat(orchestration): refactor jerarquico de deliberate-plan.sh con orca prioritario (T-135)
- feat(T-134): cierre de tarea
- feat(orchestration): emision de skills.forbidden en seccion 1 de generate-reviewer-spec.sh (T-134)
- feat(orchestration): generador determinista lib/generate-reviewer-spec.sh desde perfiles SSOT (T-134)
- feat(T-133): cierre de tarea
- feat(orchestration): cliente unificado lib/orca-client.sh y resolucion portable (T-133)
- feat(T-132): cierre de tarea
- feat(design-digest): resolucion de research archivado en compuerta scout e historico (T-132)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(T-129): cierre de tarea
- feat(planning): compuerta estricta scout-first y verificacion en design-digest (T-129)
- feat(T-128): cierre de tarea
- feat(worktree-merge): puente de rescate de deliberacion previo al desmontaje de worktree (T-128)
- feat(T-127): cierre de tarea
- feat(tests): extender suite con Check 35 y actualizar denominador 34->35 (T-127)
- feat(T-126): cierre de tarea
- feat(orchestration): integrar bucle de deliberacion en worktree-dispatch y parallel-orchestration (T-126)
- feat(T-125): cierre de tarea
- feat(profiles): formalizar contratos de handover y deliberación en perfiles declarativos (T-125)
- feat(T-124): cierre de tarea
- feat(deliberation): persistencia nombrada deliberation-TASK_ID para handover multi-sesión (T-124)
- feat(T-123): cierre de tarea
- feat(hardening): robustecer derivación de claves, higiene AGENTS.md/gitignore y sonda fleet-doctor (T-123)
- feat(T-122): cierre de tarea
- feat(tests): implementar check 34 y actualizar denominador a 34 en suite (T-122)
- feat(T-121): cierre de tarea
- feat(digest): implementar design-digest.sh integrado en close-task (T-121)
- feat(T-120): cierre de tarea
- feat(workflow): integrar deliberación autónoma y executive design digest en session-start (T-120)
- feat(T-119): cierre de tarea
- feat(deliberation): implementar motor determinista deliberate-plan.sh (T-119)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)

### 🐛 Bug Fixes

- fix(digest): sanear enlace relativo en T-159 y blindar rutas absolutas en design-digest.sh
- fix(audit-repo): correccion de literal changelog.md en propuesta y test de regresion (T-148)
- fix(tests): corregir locale en grep de Fase 2, purgar residuo del indice y sincronizar cabecera (T-127)
- fix(tests): hacer autocontenida la prueba de redacción en check 34 vía catálogo fixture (T-122)
- fix: revertear IPs reales de Tailscale (frontera portable, check 22)
- fix: actualizar IPs y descripciones del equipo
- fix(hygiene): no afirmar limpio sin repo y escanear untracked (T-116)
- fix(hygiene): no afirmar 'limpio' sin repo y escanear untracked (T-116)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)

### 📚 Documentación

- docs(pilot): registrar telemetria e intervencion por aborto de T-160
- docs(pilot): registrar telemetria de T-159 en informe de autonomia
- docs(pilot): registrar telemetria de T-158 en informe de autonomia
- docs(T-153): documentar uso, limites y advertencia de seguridad de AGY_ALLOW_DIRTY
- docs(T-145): precisiones de causalidad, trafico cli medido y reapertura formal
- docs(orchestrator): informe final y dictamen no-go del piloto paralelo (T-145)
- docs(T-144): marcar criterios completados con evidencia en task-144.md
- docs(tasks): precisar honestidad en criterios de deliberación y medición de T-142
- docs(orchestrator): cerrar tarea T-141 pre-flight del gate y batería de calibración concurrente
- docs(orchestrator): cerrar tarea T-140 informe de observación del ciclo
- docs(orchestrator): informe de observación del ciclo con criterio de paso al paralelo (T-140)
- docs(orchestrator): cerrar tarea T-139 verificación recolector eventos Orca
- docs(orchestrator): verificar empíricamente recolector de eventos Orca en host (T-139)
- docs(orchestration): delta T-138 alineacion whitelist orca-client, evidencia help y deduplicacion
- docs(orchestration): documentacion canónica del ciclo de vida Orca y decisión de backlog (T-138)
- docs(inbox): registrar idea de front-door, orca y kb soberana
- docs(orchestration): documentacion de semantica de rondas y evaluacion estatica (T-135)
- docs(sprint-22): registrar captura de videos e incorporar ajustes obligatorios de research
- docs(sprint-22): propuesta de planning, contratos y research scout
- docs(sprint-21): registro de research scout y alternativas de arquitectura multi-agente
- docs(sprint-21): plan de sprint y contratos T-124..T-127 (arquitectura multi-agente)
- docs(task): registrar contrato T-123 y ampliar Sprint 20 (4/5)
- docs(task): registrar contrato T-122 (Check 34 suite deliberación y digests)
- docs(task): registrar contrato T-121 (generador de digest de diseño en close-task)
- docs(task): registrar contrato T-120 (workflow session-start con deliberación)
- docs(planning): preparar sprint 20 y contrato T-119 (deliberación autónoma)
- docs(inbox): capturar idea Bane (deep research self-hosted) para evaluación
- docs(sprint-19): ampliar con pack de secretos (T-117, T-118) y decisiones de T-116/T-115
- docs(sprint-19): planning — tema versiones, 3 ideas archivadas, contratos T-113..T-116

### 🔧 Mantenimiento

- chore(T-155): cierre de tarea T-155
- chore(sprint-28): enmienda de planning con piloto opcion D y mini-sprint bane (T-155 a T-161)
- chore(sprint-28): planificacion de sprint 28 (T-155 a T-157)
- chore: archive sprint-27-core [v1.23.0]
- chore(T-151): marcar autorizacion de cierre y merge por el rele
- chore(sprint-27): planificacion de sprint 27 (T-151 a T-154)
- chore: archive sprint-26-core [v1.22.0]
- chore(sprint-26): enmienda de planning con T-149 y T-150
- chore(sprint-26): triage del inbox de planning, adopcion de T-148 y archivado de capturas
- chore(sprint-26): enmienda al planning con contrato T-147 y disposicion de candidatas
- chore(sprint-26): planificacion inicial y contrato de gobernanza T-146
- chore: archive sprint-25-core [v1.21.0]
- chore(sprint-25): planificacion formal de despacho paralelo controlado y piloto del gate de t-140
- chore: archive sprint-24-core [v1.20.0]
- chore(sprint-24): planificacion formal de deliberacion en produccion y ciclo de vida orca
- chore: archive sprint-23-core [v1.19.0]
- chore(sprint-23): planificacion formal de revisor ejecutor con orca ade
- chore: archive sprint-22-core [v1.18.0]
- chore: archive sprint-21 [v1.17.0]
- chore: archive sprint-20 [v1.16.0]
- chore: archive sprint-19 [v1.15.0]
- chore: archive sprint-19-core

## [1.23.0] — sprint-27 — 2026-11-01

### ✨ Features

- feat(T-154): cierre de tarea T-154
- feat(T-154): bateria de calibracion y reporte de paridad revisor-vs-rele
- feat(T-153): cierre de tarea T-153
- feat(T-153): guardas de seguridad, aislamiento read-only y certificacion git-limpio para agy
- feat(T-152): cierre de tarea T-152
- feat(T-152): cableado de antigravity cli (agy) como tier 1 en deliberate-plan.sh
- feat(T-151): cierre de tarea T-151
- feat(T-151): trial de liveness del worker de inferencia en deliberacion (LIVENESS_DESCARTADO)
- feat(T-150): cierre de tarea T-150
- feat(T-150): fallback determinista de mensaje de commit en close-task.sh en ramas no-feat
- feat(T-149): cierre de tarea
- feat(T-149): gate mecanico fail-closed de skills declaradas en plan
- feat(T-148): cierre de tarea
- feat(T-147): cierre de tarea
- feat(governance): formalizacion del flujo de dos niveles y compuertas desacopladas (T-147)
- feat(T-146): cierre de tarea
- feat(orchestrator): cierre de sprint en invocación única concatenada y determinista (T-146)
- feat(T-145): cierre de tarea
- feat(T-144): cierre de tarea
- feat(orchestrator): estabilidad de terminales, censo worker-list y recoleccion de basura (T-144)
- feat(T-143): cierre de tarea
- feat(orchestrator): aislamiento concurrente de variables y archivos de contexto (T-143)
- feat(T-142): cierre de tarea
- feat(lib): adaptador reactivo Orca ADE con matching de dispatch y acuse FIFO (T-142)
- feat(benchmarks): arnés determinista de calibración concurrente y telemetría de gate (T-141)
- feat(T-138): cierre de tarea
- feat(T-137): cierre de tarea
- feat(deliberate): actualizar cabecera y ayuda de deliberate-plan.sh con precedencia y timeout 60s (T-137)
- feat(T-136): cierre de tarea
- feat(tests): Check 37 certificacion E2E revisor ejecutor y denominador 36->37
- feat(T-135): cierre de tarea
- feat(deliberate): timeout Orca a 60s, robustez en extracción JSON de terminal y peor caso ~66s
- feat(orchestration): refactor jerarquico de deliberate-plan.sh con orca prioritario (T-135)
- feat(T-134): cierre de tarea
- feat(orchestration): emision de skills.forbidden en seccion 1 de generate-reviewer-spec.sh (T-134)
- feat(orchestration): generador determinista lib/generate-reviewer-spec.sh desde perfiles SSOT (T-134)
- feat(T-133): cierre de tarea
- feat(orchestration): cliente unificado lib/orca-client.sh y resolucion portable (T-133)
- feat(T-132): cierre de tarea
- feat(design-digest): resolucion de research archivado en compuerta scout e historico (T-132)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(T-129): cierre de tarea
- feat(planning): compuerta estricta scout-first y verificacion en design-digest (T-129)
- feat(T-128): cierre de tarea
- feat(worktree-merge): puente de rescate de deliberacion previo al desmontaje de worktree (T-128)
- feat(T-127): cierre de tarea
- feat(tests): extender suite con Check 35 y actualizar denominador 34->35 (T-127)
- feat(T-126): cierre de tarea
- feat(orchestration): integrar bucle de deliberacion en worktree-dispatch y parallel-orchestration (T-126)
- feat(T-125): cierre de tarea
- feat(profiles): formalizar contratos de handover y deliberación en perfiles declarativos (T-125)
- feat(T-124): cierre de tarea
- feat(deliberation): persistencia nombrada deliberation-TASK_ID para handover multi-sesión (T-124)
- feat(T-123): cierre de tarea
- feat(hardening): robustecer derivación de claves, higiene AGENTS.md/gitignore y sonda fleet-doctor (T-123)
- feat(T-122): cierre de tarea
- feat(tests): implementar check 34 y actualizar denominador a 34 en suite (T-122)
- feat(T-121): cierre de tarea
- feat(digest): implementar design-digest.sh integrado en close-task (T-121)
- feat(T-120): cierre de tarea
- feat(workflow): integrar deliberación autónoma y executive design digest en session-start (T-120)
- feat(T-119): cierre de tarea
- feat(deliberation): implementar motor determinista deliberate-plan.sh (T-119)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)

### 🐛 Bug Fixes

- fix(audit-repo): correccion de literal changelog.md en propuesta y test de regresion (T-148)
- fix(tests): corregir locale en grep de Fase 2, purgar residuo del indice y sincronizar cabecera (T-127)
- fix(tests): hacer autocontenida la prueba de redacción en check 34 vía catálogo fixture (T-122)
- fix: revertear IPs reales de Tailscale (frontera portable, check 22)
- fix: actualizar IPs y descripciones del equipo
- fix(hygiene): no afirmar limpio sin repo y escanear untracked (T-116)
- fix(hygiene): no afirmar 'limpio' sin repo y escanear untracked (T-116)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)

### 📚 Documentación

- docs(T-153): documentar uso, limites y advertencia de seguridad de AGY_ALLOW_DIRTY
- docs(T-145): precisiones de causalidad, trafico cli medido y reapertura formal
- docs(orchestrator): informe final y dictamen no-go del piloto paralelo (T-145)
- docs(T-144): marcar criterios completados con evidencia en task-144.md
- docs(tasks): precisar honestidad en criterios de deliberación y medición de T-142
- docs(orchestrator): cerrar tarea T-141 pre-flight del gate y batería de calibración concurrente
- docs(orchestrator): cerrar tarea T-140 informe de observación del ciclo
- docs(orchestrator): informe de observación del ciclo con criterio de paso al paralelo (T-140)
- docs(orchestrator): cerrar tarea T-139 verificación recolector eventos Orca
- docs(orchestrator): verificar empíricamente recolector de eventos Orca en host (T-139)
- docs(orchestration): delta T-138 alineacion whitelist orca-client, evidencia help y deduplicacion
- docs(orchestration): documentacion canónica del ciclo de vida Orca y decisión de backlog (T-138)
- docs(inbox): registrar idea de front-door, orca y kb soberana
- docs(orchestration): documentacion de semantica de rondas y evaluacion estatica (T-135)
- docs(sprint-22): registrar captura de videos e incorporar ajustes obligatorios de research
- docs(sprint-22): propuesta de planning, contratos y research scout
- docs(sprint-21): registro de research scout y alternativas de arquitectura multi-agente
- docs(sprint-21): plan de sprint y contratos T-124..T-127 (arquitectura multi-agente)
- docs(task): registrar contrato T-123 y ampliar Sprint 20 (4/5)
- docs(task): registrar contrato T-122 (Check 34 suite deliberación y digests)
- docs(task): registrar contrato T-121 (generador de digest de diseño en close-task)
- docs(task): registrar contrato T-120 (workflow session-start con deliberación)
- docs(planning): preparar sprint 20 y contrato T-119 (deliberación autónoma)
- docs(inbox): capturar idea Bane (deep research self-hosted) para evaluación
- docs(sprint-19): ampliar con pack de secretos (T-117, T-118) y decisiones de T-116/T-115
- docs(sprint-19): planning — tema versiones, 3 ideas archivadas, contratos T-113..T-116

### 🔧 Mantenimiento

- chore(T-151): marcar autorizacion de cierre y merge por el rele
- chore(sprint-27): planificacion de sprint 27 (T-151 a T-154)
- chore: archive sprint-26-core [v1.22.0]
- chore(sprint-26): enmienda de planning con T-149 y T-150
- chore(sprint-26): triage del inbox de planning, adopcion de T-148 y archivado de capturas
- chore(sprint-26): enmienda al planning con contrato T-147 y disposicion de candidatas
- chore(sprint-26): planificacion inicial y contrato de gobernanza T-146
- chore: archive sprint-25-core [v1.21.0]
- chore(sprint-25): planificacion formal de despacho paralelo controlado y piloto del gate de t-140
- chore: archive sprint-24-core [v1.20.0]
- chore(sprint-24): planificacion formal de deliberacion en produccion y ciclo de vida orca
- chore: archive sprint-23-core [v1.19.0]
- chore(sprint-23): planificacion formal de revisor ejecutor con orca ade
- chore: archive sprint-22-core [v1.18.0]
- chore: archive sprint-21 [v1.17.0]
- chore: archive sprint-20 [v1.16.0]
- chore: archive sprint-19 [v1.15.0]
- chore: archive sprint-19-core

## [1.22.0] — sprint-26 — 2026-10-31

### ✨ Features

- feat(T-150): cierre de tarea T-150
- feat(T-150): fallback determinista de mensaje de commit en close-task.sh en ramas no-feat
- feat(T-149): cierre de tarea
- feat(T-149): gate mecanico fail-closed de skills declaradas en plan
- feat(T-148): cierre de tarea
- feat(T-147): cierre de tarea
- feat(governance): formalizacion del flujo de dos niveles y compuertas desacopladas (T-147)
- feat(T-146): cierre de tarea
- feat(orchestrator): cierre de sprint en invocación única concatenada y determinista (T-146)
- feat(T-145): cierre de tarea
- feat(T-144): cierre de tarea
- feat(orchestrator): estabilidad de terminales, censo worker-list y recoleccion de basura (T-144)
- feat(T-143): cierre de tarea
- feat(orchestrator): aislamiento concurrente de variables y archivos de contexto (T-143)
- feat(T-142): cierre de tarea
- feat(lib): adaptador reactivo Orca ADE con matching de dispatch y acuse FIFO (T-142)
- feat(benchmarks): arnés determinista de calibración concurrente y telemetría de gate (T-141)
- feat(T-138): cierre de tarea
- feat(T-137): cierre de tarea
- feat(deliberate): actualizar cabecera y ayuda de deliberate-plan.sh con precedencia y timeout 60s (T-137)
- feat(T-136): cierre de tarea
- feat(tests): Check 37 certificacion E2E revisor ejecutor y denominador 36->37
- feat(T-135): cierre de tarea
- feat(deliberate): timeout Orca a 60s, robustez en extracción JSON de terminal y peor caso ~66s
- feat(orchestration): refactor jerarquico de deliberate-plan.sh con orca prioritario (T-135)
- feat(T-134): cierre de tarea
- feat(orchestration): emision de skills.forbidden en seccion 1 de generate-reviewer-spec.sh (T-134)
- feat(orchestration): generador determinista lib/generate-reviewer-spec.sh desde perfiles SSOT (T-134)
- feat(T-133): cierre de tarea
- feat(orchestration): cliente unificado lib/orca-client.sh y resolucion portable (T-133)
- feat(T-132): cierre de tarea
- feat(design-digest): resolucion de research archivado en compuerta scout e historico (T-132)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto global (T-130)
- feat(T-129): cierre de tarea
- feat(planning): compuerta estricta scout-first y verificacion en design-digest (T-129)
- feat(T-128): cierre de tarea
- feat(worktree-merge): puente de rescate de deliberacion previo al desmontaje de worktree (T-128)
- feat(T-127): cierre de tarea
- feat(tests): extender suite con Check 35 y actualizar denominador 34->35 (T-127)
- feat(T-126): cierre de tarea
- feat(orchestration): integrar bucle de deliberacion en worktree-dispatch y parallel-orchestration (T-126)
- feat(T-125): cierre de tarea
- feat(profiles): formalizar contratos de handover y deliberación en perfiles declarativos (T-125)
- feat(T-124): cierre de tarea
- feat(deliberation): persistencia nombrada deliberation-TASK_ID para handover multi-sesión (T-124)
- feat(T-123): cierre de tarea
- feat(hardening): robustecer derivación de claves, higiene AGENTS.md/gitignore y sonda fleet-doctor (T-123)
- feat(T-122): cierre de tarea
- feat(tests): implementar check 34 y actualizar denominador a 34 en suite (T-122)
- feat(T-121): cierre de tarea
- feat(digest): implementar design-digest.sh integrado en close-task (T-121)
- feat(T-120): cierre de tarea
- feat(workflow): integrar deliberación autónoma y executive design digest en session-start (T-120)
- feat(T-119): cierre de tarea
- feat(deliberation): implementar motor determinista deliberate-plan.sh (T-119)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(fleet): vista agregada del desfase de versión (T-115)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)

### 🐛 Bug Fixes

- fix(audit-repo): correccion de literal changelog.md en propuesta y test de regresion (T-148)
- fix(tests): corregir locale en grep de Fase 2, purgar residuo del indice y sincronizar cabecera (T-127)
- fix(tests): hacer autocontenida la prueba de redacción en check 34 vía catálogo fixture (T-122)
- fix: revertear IPs reales de Tailscale (frontera portable, check 22)
- fix: actualizar IPs y descripciones del equipo
- fix(hygiene): no afirmar limpio sin repo y escanear untracked (T-116)
- fix(hygiene): no afirmar 'limpio' sin repo y escanear untracked (T-116)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)

### 📚 Documentación

- docs(T-145): precisiones de causalidad, trafico cli medido y reapertura formal
- docs(orchestrator): informe final y dictamen no-go del piloto paralelo (T-145)
- docs(T-144): marcar criterios completados con evidencia en task-144.md
- docs(tasks): precisar honestidad en criterios de deliberación y medición de T-142
- docs(orchestrator): cerrar tarea T-141 pre-flight del gate y batería de calibración concurrente
- docs(orchestrator): cerrar tarea T-140 informe de observación del ciclo
- docs(orchestrator): informe de observación del ciclo con criterio de paso al paralelo (T-140)
- docs(orchestrator): cerrar tarea T-139 verificación recolector eventos Orca
- docs(orchestrator): verificar empíricamente recolector de eventos Orca en host (T-139)
- docs(orchestration): delta T-138 alineacion whitelist orca-client, evidencia help y deduplicacion
- docs(orchestration): documentacion canónica del ciclo de vida Orca y decisión de backlog (T-138)
- docs(inbox): registrar idea de front-door, orca y kb soberana
- docs(orchestration): documentacion de semantica de rondas y evaluacion estatica (T-135)
- docs(sprint-22): registrar captura de videos e incorporar ajustes obligatorios de research
- docs(sprint-22): propuesta de planning, contratos y research scout
- docs(sprint-21): registro de research scout y alternativas de arquitectura multi-agente
- docs(sprint-21): plan de sprint y contratos T-124..T-127 (arquitectura multi-agente)
- docs(task): registrar contrato T-123 y ampliar Sprint 20 (4/5)
- docs(task): registrar contrato T-122 (Check 34 suite deliberación y digests)
- docs(task): registrar contrato T-121 (generador de digest de diseño en close-task)
- docs(task): registrar contrato T-120 (workflow session-start con deliberación)
- docs(planning): preparar sprint 20 y contrato T-119 (deliberación autónoma)
- docs(inbox): capturar idea Bane (deep research self-hosted) para evaluación
- docs(sprint-19): ampliar con pack de secretos (T-117, T-118) y decisiones de T-116/T-115
- docs(sprint-19): planning — tema versiones, 3 ideas archivadas, contratos T-113..T-116

### 🔧 Mantenimiento

- chore(sprint-26): enmienda de planning con T-149 y T-150
- chore(sprint-26): triage del inbox de planning, adopcion de T-148 y archivado de capturas
- chore(sprint-26): enmienda al planning con contrato T-147 y disposicion de candidatas
- chore(sprint-26): planificacion inicial y contrato de gobernanza T-146
- chore: archive sprint-25-core [v1.21.0]
- chore(sprint-25): planificacion formal de despacho paralelo controlado y piloto del gate de t-140
- chore: archive sprint-24-core [v1.20.0]
- chore(sprint-24): planificacion formal de deliberacion en produccion y ciclo de vida orca
- chore: archive sprint-23-core [v1.19.0]
- chore(sprint-23): planificacion formal de revisor ejecutor con orca ade
- chore: archive sprint-22-core [v1.18.0]
- chore: archive sprint-21 [v1.17.0]
- chore: archive sprint-20 [v1.16.0]
- chore: archive sprint-19 [v1.15.0]
- chore: archive sprint-19-core

## [1.21.0] — sprint-25 — 2026-10-31

### ✨ Features / Orquestación y Resiliencia

- feat(orchestrator): informe final y evaluación de compuerta GO/NO-GO del piloto paralelo (T-145)
- feat(orchestrator): estabilidad de terminales, censo worker-list y recolección de basura con terminal-reaper.sh (T-144)
- feat(orchestrator): aislamiento concurrente de variables de entorno y archivos de contexto (T-143)
- feat(lib): adaptador reactivo Orca ADE con matching de dispatch y acuse FIFO (T-142)
- feat(benchmarks): arnés determinista de calibración concurrente y telemetría de gate (T-141)

### 📚 Documentación

- docs(sprint-25): Despacho paralelo controlado, validación del gate de paralelismo y dictamen formal NO-GO (T-141 a T-145)

## [1.20.0] — sprint-24 — 2026-10-30

### ✨ Features / Gobernanza

- feat(orchestrator): informe de observación del ciclo con telemetría real y criterio de paso al paralelo (T-140)
- feat(orchestrator): verificación empírica del recolector de eventos reactivo de Orca en host (T-139)
- feat(orchestration): runbook canónico del ciclo de vida Orca, aislamiento env -i y alineación de docs (T-138)
- feat(deliberate): alineación de ayuda y cabecera de deliberate-plan.sh con precedencia y timeout 60s (T-137)

### 📚 Documentación

- docs(sprint-24): Deliberación en producción durante un ciclo completo con el revisor vivo (T-137 a T-140)

## [1.19.0] — sprint-23 — 2026-10-30

### ✨ Features

- feat(tests): Check 37 certificación E2E revisor ejecutor y denominador 36->37 (T-136)
- feat(deliberate): timeout Orca a 60s, robustez en extracción JSON de terminal y peor caso ~66s (T-135)
- feat(orchestration): refactor jerárquico de deliberate-plan.sh con orca prioritario y degradación segura (T-135)
- feat(orchestration): generador determinista lib/generate-reviewer-spec.sh desde perfiles SSOT y emisión de skills prohibidas (T-134)
- feat(orchestration): cliente unificado lib/orca-client.sh y resolución portable de runtime (T-133)

### 📚 Documentación

- docs(sprint-23): Revisor Ejecutor con Orca ADE, arbitraje multi-nivel y verificación autónoma

## [1.18.0] — sprint-22 — 2026-10-29

### ✨ Features

- feat(design-digest): resolucion de research archivado en compuerta scout e historico (T-132)
- feat(tests): ensayo E2E del bucle multi-agente con Check 36 y denominador 36 (T-131)
- feat(routing): cascada de inferencia y fallback resiliente con presupuesto temporal global (T-130)
- feat(workflow): compuerta obligatoria de prospeccion scout y auditoria en planning (T-129)
- feat(orchestration): puente de deliberacion worktree -> checkout principal antes de purga (T-128)

### 📚 Documentación

- docs(sprint-22): prospección tecnológica scout a $0 tokens y contratos de resiliencia multi-agente

## [1.17.0] — sprint-21 — 2026-10-29

### ✨ Features

- feat(tests): extender suite con Check 35 y actualizar denominador 34->35 (T-127)
- feat(orchestration): integrar bucle de deliberacion en worktree-dispatch y parallel-orchestration (T-126)
- feat(profiles): formalizar contratos de handover y deliberación en perfiles declarativos (T-125)
- feat(deliberation): persistencia y handover de deliberación multi-sesión vía deliberation-${TASK_ID}.json (T-124)

### 🐛 Bug Fixes

- fix(tests): corregir locale en grep de Fase 2, purgar residuo del indice y sincronizar cabecera (T-127)

### 📚 Documentación

- docs(sprint-21): registro de research scout y alternativas de arquitectura multi-agente

## [1.16.0] — sprint-20 — 2026-10-28

### ✨ Features

- feat(hardening): derivación determinista de claves sin catálogo, higiene AGENTS.md/gitignore y sonda fleet-doctor (T-123)
- feat(tests): extensión de suite con check 34 y denominador 34/34 autocontenido (T-122)
- feat(digest): generador histórico design-digest.sh integrado fail-closed en close-task (T-121)
- feat(workflow): integrar deliberación autónoma y executive design digest en session-start (T-120)
- feat(deliberation): motor determinista de arbitraje Coder-Reviewer a coste $0 con timeout 5s y degradación SIN_REVISOR (T-119)

### 🐛 Bug Fixes

- fix(tests): hacer autocontenida la prueba de redacción en check 34 vía catálogo fixture (T-122)

### 📚 Documentación

- docs(sprint-20): arquitectura de deliberación cruzada, contratos T-119..T-123 y Executive Design Digests

## [1.15.0] — sprint-19 — 2026-10-28

### ✨ Features

- feat(secrets): redact.sh obligatorio y normas de secretos coherentes (T-118)
- feat(secrets): secrets.sh como único punto que escribe valores (T-117)
- feat(fleet): vista agregada del desfase de versión de la flota (T-115)
- feat(release): sincronizar VERSION al cerrar el sprint (T-113)

### 🐛 Bug Fixes

- fix(hygiene): no afirmar limpio sin repo y escanear untracked (T-116)
- fix(changelog): elegir PREV_TAG por orden de versión (T-114)

### 📚 Documentación

- docs(sprint-19): formalización y cierre del sprint de versiones y seguridad de secretos (T-113 a T-118)

## [1.14.0] — sprint-18 — 2026-10-23

### ✨ Features

- feat(orchestrate): informe de lote read-only (report) — subcomando read-only con veredicto y degradación SIN_RUNTIME (T-112)
- feat(install): wrapper portable agent_cp_n y migración de las 11 copias no destructivas (T-110)

### 🐛 Bug Fixes

- fix(locator): --path honra las excepciones del repo escaneado (T-106)
- fix(docs): unificar el literal CHANGELOG.md → changelog.md y condicionar 4b/5 (T-109)
- fix(changelog): semver ignora Unreleased, cae al tag + check 26 (T-108)

### 📚 Documentación

- docs(portability): sanea frontera portable de romensuarez-web y corrige locator --path (T-106)
- docs(idea): captura REA / inspeccion clean-room de MCPs
- docs(sprint-18): planning — roadmap saneado, ideas archivadas, sprint files y contratos T-106..112

## [1.13.0] — sprint-17 — 2026-10-16

### ✨ Features

- feat(orchestration): sonda_runtime sin abortar, run-flow con parada en gate y fail-soft
- feat(worktree): gate de disco fail-closed en dispatch (ADR 004)
- feat(worktree): worktree-gc.sh purga de huérfanos con dry-run y apply
- feat(worktree): ubicación canónica hermano-fuera-del-árbol en los 3 scripts
- feat(dispatch): dispatcher dual Orca/Git-nativo + contrato JSON intacto en --force
- feat(dispatch): declaración de satélites + excluir registro local
- feat(map): mapa de flujos generado desde critical-flows.md con niveles C4 y check de sincronizacion (T-102)
- feat(promote): publicar la rama de tarea en origin, relajar el merge y abrir PR con gh (T-101)
- feat(install): bloque de estado del working tree con rutas relativas (T-096)
- feat(secrets): gates opt-in de revocadas y cobertura, con la cobertura visible en el digest (T-095)
- feat(secrets): marca de salud en install y guia del ciclo de rotacion (T-095)
- feat(secrets): descubrir variables referenciadas solo en codigo y marcarlas como falta-declarar (T-095)
- feat(secrets): materializacion boveda -> .env con freno de git y dry-run por defecto (T-095)
- feat(secrets): generador del catalogo de secretos versionado y sin valores (T-095)
- feat(secrets): verificadores de vigencia para Cloudflare, Telegram y Sentry (T-095)
- feat(secrets): etiquetar config por proyecto y documentar el limite de slugs (T-095)
- feat(secrets): clasificar shadowing con evidencia de uso y describir las carpetas (T-095)
- feat(secrets): orden por ultima modificacion, modo higiene y taxonomia de etiquetas (T-095)
- feat(secrets): localizador y auditoria de boveda con deteccion de shadowing (T-095)
- feat(audit): soporte --path y --apply en cualquier posicion en audit-repo.sh (T-094)
- feat(sync): soporte de sincronización remota desde GitHub (--remote) y paridad en check-session (T-099)
- feat: preflight inferencia local(T-098)
- feat(inference): pre-flight check-inference-gateway y runbook de inferencia local
- feat: remediacion hermes vps(T-097)
- feat(sync): snippet post-sync y flag opt-in --commit con guardias
- feat(workflows): persistir descubrimientos del scout en research del sprint (T-097)
- feat(security): port estatico de patterns SkillSpector y gate de severidad (T-093)
- feat(governance): regla global de automejora y destilacion procedimental (T-091)

### 🐛 Bug Fixes

- fix(worktree): sin basename/tail/df nuevos, gate merge con --strict y verify-goal hermano
- fix(security): restaurar el escaner y sus excepciones tras la reescritura de historia
- fix(scanner): respetar --quiet en todos los printf y corregir typo del hook (T-103)
- fix(security): sanear la exposicion de infraestructura y anadir el control que la impide (T-103)
- fix(close-task): usar echo en vez de una funcion log inexistente en el helper de validacion
- fix(scripts): verificar el cierre antes de mover el ref y actualizar el enlace del sprint (T-100)
- fix(planning): SPRINT_SIGUIENTE considera los sprints archivados y propone sprint-15
- fix(planning): requisito ROADMAP.md alineado con el estandar real del core (roadmap.md)
- fix(tasks): enlace de T-096 al task file archivado y corregir CJK residual del changelog
- fix(tasks): apuntar el enlace de T-095 al task file archivado por close-task.sh
- fix(tasks): apuntar el enlace de T-094 al task file archivado por close-task.sh
- fix(scripts): resolución dinámica de sprint y soporte amplio de tokens en close-task.sh
- fix(tasks): archivar 22 task files completados y crear los contratos pendientes de T-094/095/096
- fix(scripts): permitir mensaje personalizado y formato convencional en close-task.sh
- fix(tasks): apuntar el enlace de T-098 al task file archivado por close-task.sh
- fix(skills): endurecer infisical-secrets con flujo 2-pasos, rutas --path y borrado compartido
- fix(tasks): mover task-097.md a directorio activo para resolver enlace en tabla (T-097)
- fix(sync): no re-agregar archivos ya borrados en index a COMMIT_FILES
- fix(sync): registrar remoción git en migración de skills legacy
- fix(sync): eliminar subshell en bucle de skills para acumular TOUCHED_FILES
- fix(sync): excluir rutas ignoradas por .gitignore del staging de commit
- fix(dx): armonizar secciones de roadmap en audit-repo y templates (T-092)

### ♻️ Refactoring

- refactor(lib): extraer la verificacion previa a lib/verify-commit.sh y avisar de todo commit sin verificar (T-100)

### 📚 Documentación

- docs(sprint-17): marcar completado (3/3)
- docs(sprint-17): T-105 completada tras merge
- docs(orchestration): capas, runbook contra el runtime y batch a deprecated
- docs(tasks): contrato T-105 corregido (opción A, sin coordinator-run.sh)
- docs(sprint-17): T-107 completada tras merge
- docs(tasks): research en Caja T-107
- docs(worktree): flujo canónico, hooks de sesión, exención L2 y manifest
- docs(tasks): contrato T-107 (NUEVO, primer commit de la rama)
- docs(sprint-17): T-104 completada tras merge
- docs(tasks): contrato T-104 (NUEVO, primer commit de la rama)
- docs(sprint-17): corregir nits de revision (typo y aclaracion del digest)
- docs(sprint): sprint-17 reformulado desde la spike de Orca + research y contratos T-104/T-105
- docs(tasks): contrato T-103 con el plan de saneamiento aprobado (Fase 1 + Fase 3)
- docs(tasks): contrato de T-102 con el research integrado y las decisiones de la revision
- docs(promote): documentar el orden de --pr y su conflicto con --push (T-101)
- docs(tasks): contrato de T-101 con el research integrado y las decisiones de la revision
- docs(tasks): contrato de T-100 con la investigacion de Perplexity integrada
- docs(sprint): abrir sprint-15 con research de Perplexity y hallazgos de scouting
- docs(roadmap): registrar los dos bugs de close-*.sh con su sintoma y evidencia
- docs(sprint): marcar sprint-14 completado y actualizar roadmap al cierre
- docs(secrets): registrar el saneamiento de la boveda ejecutado en T-095
- docs(ideas): anadir seleccion de herramientas, solape de skills y propuesta de generador de mapa
- docs(ideas): captura idea de publicacion remota de tareas y mapa global de flujos
- docs(sprint): marcar T-093 como completada
- docs(sprint): marcar T-092 como completada
- docs(sprint): marcar T-091 como completada y relativizar enlaces a task files
- docs(sprint): inicializar sprint-14-core y research, actualizar roadmap y archivar ideas procesadas

### 🔧 Mantenimiento

- chore(coordinator): changelog T-105 y cierre de contrato
- chore(dispatch): manifest, changelog y cierre de contrato T-104
- chore: archive sprint-16-core
- chore: archive sprint-15-core
- chore: archive sprint-14-core
- chore: archive sprint-13-core

### 📦 Otros

- test(control-plane): check 25 run-flow para en gate, cablea deps y cae al fallback
- test(control-plane): check 24 integración y purga de worktrees + cierre T-107
- test(control-plane): check 23 despacho multi-repo (Git, Orca simulada, idempotencia)

## [Unreleased]

### ✨ Features & Universalización

- **T-098**: `scripts/agent/check-inference-gateway.sh`, pre-flight determinista y agnóstico de stack para cualquier pasarela OpenAI-compatible (FreeLLMAPI, OmniRoute, LiteLLM, vLLM, Ollama). Clasifica el estado en `OK`/`AUTH_FAIL`/`UPSTREAM_DOWN`/`UNREACHABLE`, ejecuta un probe mínimo opcional que revela el modelo realmente servido, nunca imprime la credencial, enmascara el host y expone digest `--json` para orquestadores, con códigos de salida canónicos para scripting.
- **T-098**: `docs/runbooks/local-agent-inference-runbook.md` documenta, sobre evidencia verificada con peticiones reales, el montaje de agentes locales (Hermes/OpenCode) contra pasarelas OpenAI-compatible en malla Tailscale con coste cero: taxonomía de fallos (502 por `tailscale serve` apuntando a `127.0.0.1` mientras el contenedor solo publica en la IP de Tailscale, 401 por credencial cruzada entre gateways, 503 por reintentos del combo `auto/*`, 402 por modelos que exigen clave de OpenCode), resolución de `<GATEWAY_HOST>` por MagicDNS sin literales de infraestructura versionados, y la trampa de `max_tokens` que produce falsos negativos de contenido vacío.
  - **T-099**: Sincronización remota desde GitHub mediante flag `--remote` en `scripts/agent/sync.sh` con aprovisionamiento efímero en `/tmp`, soporte para `--branch` y `--tag`, limpieza determinista mediante `trap` y paridad en `scripts/agent/check-session.sh` para actualizar satélites autónomos sin requerir un clon local del core en disco.
  - **T-104**: `scripts/agent/dispatch-satellite.sh`, despacho determinista de tareas a repositorios satélite declarados en `.agents/config/satellites.yaml` (alias → ruta, solo `~`-relativas porque se distribuye). Elige ruta Orca (`worker-start --repo/--worktree new-child`) cuando el runtime responde y ruta Git-nativa (`worktree-dispatch.sh` con cwd en el satélite, sin modificarlo salvo un redirect que preserva el JSON en `--force`) cuando no; la ausencia de Orca nunca es un error. La sonda de runtime está acotada a 15 s porque un homónimo (`/usr/bin/orca` v46.1) cuelga `status`. Ambas rutas emiten el mismo contrato JSON, el dispatcher registra cada despacho en `.agents/context/dispatched.jsonl` (append-only last-wins, excluido de git) y re-despachar es idempotente salvo `--force`. Check 23: ruta Git sin runtime (PATH mínimo), ruta Orca con stub y conteo de worktrees.
  - **T-105**: punto de entrada del coordinador sin script nuevo (el firewall lo prohibía: `orca-orchestrate.sh` ya tenía los 10 subcomandos). Sonda `sonda_runtime()` que clasifica sin abortar (`RUNTIME_OK`/`CLI_AUSENTE`/`RUNTIME_SIN_RESPUESTA`, acotada a 15 s); `check_orca()` mantiene fail-hard para los subcomandos directos; solo `run-flow` usa el clasificador para el fail-soft (sin runtime → delega en `dispatch-satellite.sh` con `route:"git-fallback"` explícito). `run-flow` cablea `create-run` → `create-task` (con `--deps`/`--parent` reales del runtime) → `dispatch-worker` → `check-events` → `create-gate` y PARA: nunca invoca `resolve-gate`. `orchestration-layers.md` documenta las tres capas y los aparcados con su estado real; el runbook cita `orca orchestration` real con el fallback al mismo nivel; `batch` queda como legado (no se borra). Check 25: el stub registra invocaciones y afirma que `resolve-gate` jamás se llama.
  - **T-107**: flujo de worktrees consolidado (estaba definido y nunca ejecutado: sin `.worktrees/`, sin `dag-state.json`, fuera del manifest). Ubicación canónica hermano-fuera-del-árbol (`<padre>/<repo>-<task-id>/`) con el mismo default en `worktree-dispatch.sh`, `worktree-merge.sh` y `dispatch-satellite.sh` (revisa el default provisional de T-104); `worktree-gc.sh` purga huérfanos (`--dry-run` por defecto, `--apply`, nunca toca principal/bloqueados/sucios); gate de disco fail-closed en `dispatch` (`WORKTREE_MIN_FREE_GB`, default 5 GB, ADR 004); `session-start` registra el worktree en el lock y `session-close` documenta cerrar-vs-merge-vs-promote; exención L2 acotada para efímeros; `parallel-orchestration.md` reescrito y en el manifest. Check 24: merge ff/squash, REJECT conserva, gc purga huérfanos sin tocar sucios.

### 🐛 Bug Fixes & Refactor

- **Fix en `scripts/agent/close-task.sh`**: Soporte completo para mensajes personalizados de commit pasados como argumento o flag `-m`. Se corrige la generación automática para cumplir la convención estándar `tipo(TASK_ID): descripcion` (o `tipo(scope): descripcion (TASK_ID)`). Asimismo, se endurece la guardia de sprint localizando dinámicamente el archivo de sprint que contiene la tarea (activo o archivado) y ampliando el regex de verificación para reconocer todos los sinónimos canónicos (`✅`, `🟢 Done`, `🟢 Completada`, `🟢 Completado`, `Done`) sin abortar erróneamente.
- **Endurecimiento de habilidad `infisical-secrets`**: Runbook y guía actualizados con patrón obligatorio de 2 pasos (`infisical login` con Machine Identity -> token efímero), resolución de secretos en subcarpetas por proyecto (`--path="/<proyecto>"`), flag `--type=shared` para eliminación de variables y especificación exacta del endpoint REST `POST /v1/auth/universal-auth/login` (evitando alucinaciones de ruta/puerto).
- **T-095**: `scripts/agent/secret-locate.sh` responde determinísticamente "¿dónde vive esta clave?" sin revelar valores. Es la pieza que elimina el bucle más caro y frecuente de un agente: buscar un secreto en la carpeta equivocada y pedirlo al usuario. Modos `--name` (carpetas donde existe la clave, avisando si está duplicada), `--list` (inventario por carpeta) y `--audit` (claves duplicadas y carpetas casi clonadas por similitud). Solo lectura, token efímero en memoria, salida `--json` para orquestadores.
- **T-095**: `verify-secrets.py` gana el modo `--source=infisical`, que audita la bóveda reutilizando el verificador de vigencia ya existente en lugar de duplicarlo. Detecta lo que ninguna herramienta detectaba por defecto: **shadowing**, es decir el mismo nombre de clave presente en varias carpetas con valores distintos, donde revocar una copia deja vivas las demás y un agente que elija la carpeta equivocada usa otra credencial sin enterarse. En la auditoría real se detectaron 17 conflictos de shadowing y 1 clave revocada.
- **T-095**: La skill `infisical-secrets` incorpora taxonomía de alcance (`scope`/`env`/`owner`/`consumers`/`rot`) y las reglas de ubicación respaldadas por medición, no por criterio subjetivo. Se corrige además una instrucción peligrosa: la skill documentaba `infisical secrets` como forma de "listar claves sin mostrar valores", cuando ese comando **imprime los valores en claro** y los vuelca en el contexto del agente y en el log de sesión. Documentar un comando que filtra secretos era en sí un agujero.
- **T-095**: La plantilla de onboarding del satélite incluye la sección de gestión de secretos con el protocolo de "no adivinar", delegando el detalle en la skill.
- **T-095**: **Corrección de un falso positivo estructural de la propia auditoría.** La detección de shadowing original marcaba como conflicto cualquier clave con el mismo nombre y valores distintos en varias carpetas. Al cruzarla con evidencia de consumo real (el hash de cada valor frente a los `.env` de la flota) se demuestra que **12 de 16 no son conflictos**: `DATABASE_URL`, `PORT`, `TELEGRAM_CHAT_ID`, `APP_URL` o `N8N_API_KEY` son configuración **por proyecto** que comparte nombre a propósito, y forzarlos a un único valor rompería servicios en marcha. La auditoría ahora clasifica: `LEGITIMO_CONFIG_POR_PROYECTO` frente a conflicto real, y quedan **4** por revisar.
- **T-096**: `install.sh` cierra con un bloque que informa del estado del working tree tras instalar, distinguiendo tres casos que antes se confundían: árbol limpio, árbol al que la instalación|superpuso archivos, y proyecto que no es repositorio git. Las rutas que se listan se **acumulan en un array en tiempo de copia**, insertado en los 14 puntos de copia del script, de modo que no puede desincronizarse de lo que realmente instala; y todas se emiten **relativas al proyecto destino**, nunca absolutas. La captura del estado previo se hace con `git status --porcelain` **después** de resolver el destino y antes de copiar nada, para poder atribuir con precisión quéarlo la instalación y qué estaba ya sucio. El bloque es puramente informativo: no altera el código de salida ni puede abortar el despliegue.
- **T-100**: `close-task.sh` actualiza el enlace de la fila del sprint al archivar el task file, con reescritura portable (`awk` POSIX y swap atómico con `mv`, nunca `sed -i` que difiere entre BSD y GNU), idempotencia por `grep -q` previo y post-verificación obligatoria: si el enlace no queda actualizado, aborta con código distinto de cero en lugar de anunciar "✅ cerrada". Se conservan los tres niveles de búsqueda del sprint file ya existentes (activo, `_archived/` y fallback al más reciente): eliminar el nivel de `_archived/` reintroduciría el bug de no poder cerrar tareas cuyo sprint ya se archivó.
- **T-100**: Ambos scripts de cierre **validan el commit antes de mover el ref**: construyen el árbol en un índice temporal (`write-tree` + `commit-tree`), lo inspeccionan con `git diff-tree -r --no-commit-id --name-status` —con `-c core.quotePath=false` para no fallar en rutas con espacios o no-ASCII— y solo entonces ejecutan `update-ref`. Si la aserción falla **no se crea ningún commit** y el repo queda intacto, sin necesidad de `git reset --soft`. Consecuencia documentada: `update-ref` **no dispara los hooks de git** (`pre-commit`, `commit-msg`), así que un repo cuyo hook bloquee commits deja de estar protegido en el commit de cierre.
- **T-100**: `close-sprint.sh` deja de stagear solo el rename. Hace **staging acotado** a sus propios ficheros (sprint, research y changelog) y **avisa** de las modificaciones ajenas que queden colgando, sin mezclarlas en el commit; queda prohibido un `git add -A` del working tree en ese script. Corrige el caso real del cierre de sprint-14, cuyo commit salió `0 insertions / 0 deletions` con las ediciones todavía sin commitear.
- **T-100** (2ª iteración, tras revisión): la verificación previa al `update-ref` se extrae a **`scripts/agent/lib/verify-commit.sh`** y se carga con `source` desde `close-task.sh` y `close-sprint.sh`, de modo que la lógica deja de estar duplicada en dos scripts (regla 8). La función `agent_verify_commit` recibe **todo por parámetros** (`root`, mensaje, patrón esperado, descripción) y ya no depende de ninguna global del script llamador, lo que elimina la inconsistencia en la que el objeto commit se creaba con `$MESSAGE` mientras el resto de la función usaba `$msg`.
- **T-100** (2ª iteración): **ningún commit sin verificar pasa en silencio**. Los seis caminos de fallback quepectrum ahora emiten un aviso explícito a `stderr` (motivo, fallback usado y cómo revisarlo a mano) mediante `agent_unverified_warning`. Invariante: entre todos los commits que crean los dos scripts de cierre, o se verifica su contenido antes de mover el ref, o se avisa de que no se ha podido.
- **T-101**: `promote-to-main.sh` publica ramas de tarea contra `main` en un solo comando. Tres flags nuevos: **`--push-source`** (publica la rama ORIGEN en origin con tracking `-u`, que antes no existía: `--push` solo empuja el destino, así que el diff que el revisor necesita nunca llegaba a origin), **`--merge-commit`** (relaja el `--ff-only` cableado en dos sitios; el fast-forward sigue siendo el valor por defecto para no cambiar el comportamiento de los llamadores actuales) y **`--pr`** (abre el PR con la CLI `gh`, ya verificada como dependencia por `fleet-doctor.sh`). `--help` documenta los flags nuevos, los que faltaban (`--skip-tests`) y la distinción explícita entre `--push` (destino) y `--push-source` (origen).
- **T-101**: Orden de operaciones corregido por seguridad: la rama origen se publica **antes** de fusionar. Con el orden inverso, si la publicación fallaba `main` ya había quedado fusionado sin que existiera el diff en origin, que es el estado a medias que la tarea prohíbe. Además, en modo `--json` stdout pasa a ser exclusivo del JSON (la salida de `git merge` y `git checkout` va a stderr): antes esos comandos contaminaban el JSON y ningún consumidor podía parsearlo.
- **T-101**: Post-condiciones explícitas en `promote-to-main.sh`, siguiendo el patrón que T-100 sentó en `lib/verify-commit.sh`: tras el push se comprueba con `git ls-remote` que la ref existe de verdad en el remoto (un `git push` puede reportar éxito y no haber publicado nada), y tras el merge se comprueba con `merge-base --is-ancestor` que la rama origen quedó realmente integrada. El pre-flight de `gh` se ejecuta antes de tocar nada, para no dejar la rama a medio camino por una dependencia ausente.
- **T-102**: Mapa de flujos de Agent OS **generado y versionado**, en dos vistas: `docs/flow-map.md` (humana, con el diagrama Mermaid que GitHub renderiza sin build ni binario) y `docs/flow-map.digest.md` (plana y acotada, para agentes). Lo genera el nuevo `scripts/agent/generate-flow-map.sh` desde **una única fuente**, `docs/critical-flows.md`: el mapa es una proyección suya, no un documento paralelo. Por eso el mapa llevaba el riesgo de convertirse en la cuarta descripción de flujos escrita a mano (junto a `critical-flows.md`, `architecture/control-plane-topology.md` y el diagrama de `AGENTS.md`), con ninguna verificable.
- **T-102**: Los **niveles C4 conservan su nombre y definen qué representan en un core bash**, porque en un núcleo de scripts no hay "contenedores" ni "componentes" canónicos: L1 Sistema (core ↔ proyecto hijo), L2 Contenedor/subsistemas, L3 Componente/scripts, L4 Código (opcional, hoy vacío a propósito). Definirlos en la fuente es lo que evita la columna decorativa.
- **T-102**: El generador es **determinista** (sin fechas ni SHAs: la misma entrada produce la misma salida byte a byte) y expone `--check`, que falla si las salidas versionadas se desincronizan de la fuente. El check 21 de la suite lo exige en cada validación, de modo que un mapa envejecido es un fallo de suite y no documentación muerta en silencio — el mismo patrón que T-100 y T-101 juntas.
- **T-102**: El generador **no lee `docs/architecture/control-plane-topology.md` en ningún caso**, verificado por comportamiento (el check 21 genera contra una raíz donde ese fichero no existe) y no con un grep: ese documento contiene hostnames reales que la política de la fuente prohíbe. El incumplimiento detectado se anota en `roadmap.md` como deuda observada; sanearlo es trabajo aparte.
- **T-103**: Saneado de la exposición de infraestructura del core (79 ficheros). El repo es **público en GitHub desde 2026-06-12** y arrastraba literales de infraestructura que la propia política del core prohíbe: 138 ocurrencias del hostname del nodo de inferencia, 147 del nodo de orquestación, 64 rutas personales, IPs Tailscale con puertos de servicio, IPs públicas de VPS y el nombre de un fichero que contenía el nombre del el nodo. Todos sustituidos por marcadores genéricos (`<nodo-inferencia>`, `<ip-nodo-principal>`, `$HOME`) sin perder el valor informativo: los puertos siguen documentando para qué sirve cada endpoint.
- **T-103**: `fleet.example.yaml` deja de ser un "ejemplo" con datos reales. Contenía el hostname del nodo real, lo que era peor que no tenerlo: quien lo leyera ya creería que esa es la convención a seguir.
- **T-103**: Nuevo escáner `scripts/agent/lib/locator-hygiene.sh` que convierte en ejecutable la política que el core tenía escrita en `docs/critical-flows.md` y nunca aplicó. Es la respuesta al mismo patrón de T-100/T-101/T-102: la regla existía y nadie la ejecutaba, así que la historia del repo la incumplía 451 veces. Con fichero de excepciones donde **cada silencio exige un motivo escrito**, y hook `pre-commit` opcional que revisa solo lo staged (~70 ms frente a los ~5 s del barrido completo).
- **T-095**: La auditoría admite gates opt-in: `--strict` falla si hay claves revocadas y `--min-coverage` falla si la cobertura de verificación baja del umbral indicado. Ninguno cambia el comportamiento por defecto. Además el digest deja de presentar el ciego como algo benigno: muestra el porcentaje de cobertura y advierte explícitamente cuando la mayoría de las claves nunca se ha verificado, que es la condición que permitió que credenciales revocadas convivieran sin ser detectadas.
- **T-095**: `install.sh` escribe al desplegar una marca de salud de secretos (`.agents/context/secrets-health.md`) con revocadas, shadowing y **cobertura de verificación**, el dato que revela cuántas credenciales nunca se han comprobado. La auditoría es tolerante a fallo: sin credenciales o sin red se omite y el despliegue continúa. **Deliberadamente no se comprueba en el pre-flight de sesión**: un aviso recurrente que rara vez exige acción es ruido que entrena a ignorar avisos; la marca solo se consulta cuando un agente trabaja con secretos y se considera caducada a los 3 meses.
- **T-095**: El catálogo descubre ahora **referencias en el código**, no solo declaraciones de `.env` y compose. Una variable usada en el código y ausente de todo lo demás es un contrato incompleto que rompe en un clon nuevo, y hasta ahora pasaba desapercibida: en `kanairos` aparecieron 4 (`N8N_INGEST_DOCS_URL`, `N8N_POLL_AND_INDEX_URL`, `N8N_WEBHOOK_URL_POLL_AND_INDEX`, `WEBMASTER_MCP_HTTP_URL`). El stack se resuelve con `detect-stack.sh` para no hardcodear extensiones, cada entrada declara su `discovered_from` y su `status` (incluida `FALTA-DECLARAR`), y el ruido de runtime (`NODE_ENV` y compañía) se filtra. Se añade `kind` como heurística `secreto`/`config` —incluyendo URL y URI, que llevan credenciales embebidas— marcada explícitamente como pista y no veredicto.
- **T-095**: `scripts/agent/materialize-secrets.sh` completa el ciclo: vuelca en el `.env` del repo los valores que la bóveda tiene para las claves que ese repo declara, usando el catálogo como contrato. Es el inverso de `import-secrets.sh` y resuelve el caso del proyecto que no puede depender de conexión para arrancar. MODO DETECCIÓN POR DEFECTO: sin `--apply` no escribe nada. Garantías verificadas en la suite: nunca imprime valores, nunca pisa un valor local sin `--force`, escribe con permisos 600, nunca escribe en `.env.example` y **aborta con exit 1 si el fichero destino no está ignorado por git**, que es la protección que evita acabar con credenciales en un commit.
- **T-095**: `scripts/agent/generate-secrets-catalog.sh` genera `.agents/config/secrets-catalog.yaml`, el contrato de secretos de un repositorio: qué claves declara, de qué carpeta de la bóveda viene cada una, qué etiquetas tiene y si sigue viva. **Nunca contiene valores.** Se versiona en git porque convierte cada cambio de contexto en algo visible en un PR, cosa que un `.env` no permite al ser una foto ciega. Degrada a `source: local-only` cuando no hay bóveda, de modo que un proyecto hijo sin Infisical también tiene catálogo. Modo `--check` para pre-flight y CI.
- **T-095**: Se amplían los verificadores de vigencia con los proveedores que faltaban en la flota: **Cloudflare** (`/user/tokens/verify`), **Telegram** (`getMe`, definitivo) y **Sentry**, este último marcado como no comprobable porque validarlo exigiría enviar un evento de prueba, es decir escribir en producción. Se corrigen dos falsos negativos del verificador: Gemini responde HTTP 400 ante una clave inválida y se reportaba como "no comprobable", y Sentry se sondeaba con GET sobre un endpoint que solo admite POST.
- **T-095**: Se etiquetan con `scope-project` + `env-dev` las 31 apariciones de las 12 claves que comparten nombre entre carpetas pero son configuración por proyecto. La auditoría **respeta la etiqueta** y las clasifica como `INTENCIONAL_SCOPE_PROJECT`, de modo que dejarán de reportarse como shadowing. Integridad verificada: 278 valores comparados contra la copia previa, **0 alterados**. Limitación descubierta durante la ejecución: los slugs de etiqueta de Infisical solo admiten minúsculas, números y guiones, por lo que la forma válida es `scope-project` y no `scope=project` (rechazada con HTTP 422).
- **T-095**: Se elimina `/configuraciones`, predecesora de `shared`, tras verificar por hash que sus 5 claves ya existían en `/shared` con valor idéntico. Se aplica **descripción a las 11 carpetas** mediante `PATCH /v2/folders`, de modo que un agente sepa qué guarda cada una sin adivinar: la de `/kanarii` advierte de las tres credenciales expuestas, y la de `/shared` declara la taxonomía obligatoria.
- **T-095**: `secret-locate.sh` incorpora la metadata real de la bóveda, que hasta ahora se ignoraba. `--list` ordena las carpetas por `lastSecretModified`, de modo que ante un conflicto de shadowing la carpeta tocada más recientemente es la canónica probable, y muestra la descripción de cada carpeta. Nuevo modo `--hygiene`, que reporta las claves sin descripción ni etiquetas para que el agente pueda proponer completarlas.
- **T-095**: La bóveda no usaba los metadatos que su propio modelo de datos ofrece: la auditoría mide **283 de 283 entradas** sin descripción y sin etiquetas. Se documenta en la skill el uso de `tags` como vía de etiquetado real (la CLI los escribe con `--tag`) y el límite honesto de que la descripción no tiene flag de escritura documentado, además de la advertencia de que `--tag` reemplaza en lugar de añadir.
- **T-095**: Saneamiento de la bóveda de secretos de la flota (ejecutado con la herramienta previa, no a ciegas). Se crea la carpeta `shared` y se migran las 5 claves transversales que vivían dispersas en `/configuraciones` (GEMINI, GOOGLE, GROQ, HF y ZAI), verificando la integridad por hash sin exponer valores. Se eliminan dos carpetas que eran clones: `/kanairos_backup` (0 claves exclusivas en toda la bóveda) y `/codigo_descargado`. Inventario: de 13 a 12 carpetas y de 236 a 207 claves únicas. Antes de borrar se verificó la exclusividad clave por clave y se dejó una copia de ambas carpetas en `~/.local/share/agent-os/secret-backups/` con permisos 600. Las 29 claves que desaparecieron de la bóveda (21 exclusivas de `/codigo_descargado` más 8 que solo existían en esas dos carpetas a la vez) siguen presentes en los repositorios locales.
- **T-098**: Suite de control plane ampliada a 13/13 con cobertura del nuevo script: ayuda sin conectividad, validación de invocación sin `--url` (código 64) y clasificación JSON de gateway inaccesible sin filtrado de secretos.
- **T-095**: Suite de control plane ampliada a 14/14 con cobertura del localizador de secretos: ayuda sin conectividad, validación de invocación sin modo de operación (código 64) y verificación de que la skill y la plantilla desaconsejan el comando que imprime valores.
- **T-094**: `scripts/agent/audit-repo.sh` adopta el contrato `--path <dir>` que ya tenían `audit-child.sh` y `setup-profiles.sh`, eliminando la última asimetría de la familia de auditoría. El parseo pasa a ser un bucle completo: `--apply` y `--path` pueden enunciarse **en cualquier posición** y combinarse (`--apply --path <dir>` y `--path <dir> --apply` son equivalentes), en lugar del chequeo posicional `[ "$1" == "--apply" ]` que ignoraba silenciosamente el resto de la lista. Una opción desconocida ahora falla con mensaje y código de error en lugar de descartarse en silencio.
- **T-094**: Se corrige la resolución de `SCRIPT_DIR` en `audit-repo.sh`: se recalculaba con ruta relativa *después* del `cd` al proyecto destino, por lo que bajo `--path` las librerías de `lib/` dejaban de cargarse y las detecciones de stack y de tracker fallaban. Ahora se resuelve de forma absoluta antes de cualquier cambio de directorio y se eliminan los dos recálculos redundantes. Se añade además salvaguarda explícita cuando `--apply` apunta a un directorio que no es un repositorio git, caso que antes se reportaba engañosamente como "hay cambios sin commitear".
- **T-094**: Se crea `docs/critical-flows.md`, el registro que `session-start.md` exige consultar y actualizar antes de cerrar cualquier tarea que toque permisos, listeners o modelos de datos, y que el repositorio no tenía. Se registra el primer flujo crítico: discrepancia entre el bind real de un servicio y el destino configurado en el proxy inverso (backend sano por vía directa, error de gateway permanente vía proxy, healthcheck en verde).

## [1.12.0] — sprint-13 — 2026-09-30

### ✨ Features & Universalización

- **T-085**: Namespacing de configuración runtime (`config/` → `.agents/config/`) blindando overlays privados (`fleet.yaml`), reubicando 12 archivos y actualizando todos los scripts y tests sin dejar rutas deprecadas.
- **T-086**: Detección defensiva de stack y runtimes en `detect-stack.sh`: resolución declarativa preservada ante la dualidad lockfile vs PATH, exportando `AGENT_OS_PACKAGE_MANAGER` y `AGENT_OS_DETECTED_LOCKFILE` con warnings formales de divergencia.
- **T-087**: Distribución universal del Core y ADR-006: instalador desatendido reejecutable e idempotente (`mv-no-rm`) pineado a release tags (`v1.11.0`+), fuente canónica `VERSION` y one-liner documentado en `README.md`.
- **T-088**: Ledger de versiones del core y auditoría de salud en satélites: herramienta `scripts/agent/audit-child.sh` 100% local y offline (cero telemetría), ledger enriquecido en `last-sync.md` y cableado del pre-flight de inicio de sesión en `AGENT_ONBOARDING.project.md`.
- **T-089**: Setup guiado y generación determinista de perfiles adaptados al stack (`scripts/agent/setup-profiles.sh`): política de artefacto regenerable con marcadores `# BEGIN/END AGENT-OS-GENERATED-STACK` y adaptación de comandos en `developer.yaml` y `AGENT_ONBOARDING.md`.
- **T-090**: Prueba ciega 0-contexto de distribución e instalación desatendida: harness determinista `tests/test-blind-distribution.sh` (5/5 hitos) y fase ciega con sujeto real en sesión fresca, verificando el descubrimiento espontáneo del pre-flight de salud y capturando 4 tropiezos para el backlog.

### 🐛 Bug Fixes & Refactor

- **Fase 0**: Reparada regresión en `detect-stack.sh` capturando `${AGENT_OS_STACK:-}` antes del blanqueo de variables, restaurando la funcionalidad de override por entorno (`AGENT_OS_STACK=override detect_stack`).

## [1.11.0] — sprint-12 — 2026-09-29

### ✨ Features & Universalización

- **T-080**: Purga extendida de infraestructura personal en workflows (`session-start.md`, `session-close.md`), skills (`orchestrator`, `remote-admin`, `coolify-admin`), scripts (`discover-fleet.sh`) y templates (`fleet.example.yaml`, `agent-registry.yaml`).
- **T-081**: Blindaje de portabilidad shell: función `portable_timeout` unificada en `scripts/agent/lib/portable-timeout.sh`, validación de `AGENT_OS_PATH` por marcadores canónicos, pre-flight de permisos de escritura `[ -w ]`, trazabilidad de commit SHA del core en `last-sync.md` y robustez con `set -euo pipefail`.
- **T-082**: Coherencia de gobernanza y precedencia de perfiles: formalización canónica en `.agents/profiles/README.md` (`.yaml` declarativo estructurado > `.md` narrativo), resolución de ambigüedades en `AGENT_ONBOARDING.md` y renombrado preventivo a `changelog-workflow.md` para evitar colisiones case-insensitive en macOS.
- **T-083**: Estandarización de interfaz CLI unificada mediante `scripts/agent/lib/cli-help.sh` con flag `-h`/`--help` en la primera línea ejecutable de los 15 scripts del core, y normalización canónica de skills a directorios con `SKILL.md` (migración de `external-inbox/SKILL.md`).
- **T-084**: Validación y pilotaje empírico del core portable en repositorio real satélite (`romensuarez-web`): sincronización no destructiva (`sync.sh`), migración automática de skills legacy preservando personalizaciones locales, superación del protocolo de prueba ciega 0-contexto (H1-H5') y documentación del riesgo operativo de la dualidad `bun.lock`/`npm`.

### 🐛 Bug Fixes & Refactor

- **T-080**: Eliminadas referencias fijas a `$HOME`, `/Users`, endpoints privados y sockets de producción.
- **T-081**: Eliminada duplicación de lógica de timeouts en bash y reemplazada invocación de `which` por `shutil.which` en Python.
- **T-083**: Normalizada sintaxis de scripts de Cloudflare DNS y armonizado vocabulario de fases y gatillos en rules y workflows.
- **T-084**: Corregida migración legacy en `sync.sh` sustituyendo `rm -f` por `mv` para permitir la reconciliación segura y no destructiva de personalizaciones locales.

### 📚 Documentación & Trazabilidad

- **T-084**: Acta de pilotaje formalizada en `.agents/tasks/task-084.md` con transcripción verbatim, rúbrica de evaluación externa y documentación de la dualidad técnica entre lockfile declarado y runtime del anfitrión.

## [1.10.0] — sprint-11 — 2026-09-29

### ✨ Features & Universalización

- **T-067**: `fleet-doctor.sh`: diagnóstico determinista de flota y Check 12 condicional en `validate-control-plane.sh`.
- **T-069**: Blindaje de `install.sh`: rutas dinámicas, pre-flights, `--check`, `set -euo pipefail`, instala `AGENT_ONBOARDING.md`, `sync.sh` no destructivo.
- **T-070**: Regla global `deterministic-execution.md` y resolución de contradicciones entre reglas existentes.
- **T-071**: Reparación del descubrimiento 0-contexto: inventario de skills, eliminación de referencias fantasma, inbox canónico y secuencia de boot `AGENT_ONBOARDING.md`.
- **T-072**: Purga de infraestructura personal en scripts y config (`$HOME`, IPs fijas; `fleet.yaml` como overlay privado).
- **T-073**: Reglas, skills y perfiles agnósticos de stack, flota y herramientas propietarias.
- **T-074**: `detect-stack.sh` universal (11 stacks soportados: Python, TypeScript, JavaScript, Go, Rust, Java, PHP, Ruby, .NET, Bun, Static) con fallback honesto `unknown`.
- **T-076**: Instalación selectiva de skills por stack (`--minimal`/`--full`, manifiesto `config/skills-manifest.yaml`).
- **T-077**: `tool-inventory` y `repo-onboarding`: detección de stack, CI/CD (.github, .gitlab-ci, Jenkins), IaC (*.tf, docker-compose) y CLIs cloud (`aws`, `gcloud`, `az`).

### 🐛 Bug Fixes & Portabilidad

- **T-066**: Fix de renderizado y configuración en Homepage en producción.
- **T-068**: Saneamiento definitivo de Homepage en producción (dominios ficticios, ping `/health`, Ollama paramétrico).
- **T-075**: Barrido integral de portabilidad shell: compatibilidad Linux y macOS, comprobación determinista de dependencias requeridas.

### 📚 Documentación

- **T-078**: Higiene documental del core: unificación de versiones en changelog, roadmap sincronizado, integración de `DEFINITION_OF_DONE.md` en `AGENTS.md` y sanitización agnóstica de runbooks.

## [1.9.0] — sprint-10 — 2026-09-27

### ✨ Features

- feat: coolify compose deployment (T-065)
- feat: agnostic homepage generator (T-064)
- feat: dx searxng github widgets (T-063)
- feat: ai inference widgets (T-062)
- feat: multi node glances telemetry (T-061)
- feat(homepage): isolate docker socket via ro proxy and 32m limit (T-060)

### 📚 Documentación

- docs(runbooks): add coolify homepage deployment runbook with compose and mcp tooling
- docs(runbooks): add homepage security hardening runbook
- docs(runbooks): add glances multi-node telemetry setup runbook
- docs(sprint): initialize sprint-10-core planning and roadmap

## [1.8.0] — sprint-09 — 2026-09-27

### ✨ Features

- feat: deterministic promotion to main and cycle close (T-059)
- feat: core distribution and test hardening (T-058)
- feat: parallel orchestration engine and workflow (T-057)
- feat: declarative specialist profiles with rich frontmatter (T-056)
- feat: worktree lifecycle engine and atomic merge (T-055)
- feat: deterministic goals engine and quality gates (T-054)

### 🐛 Bug Fixes

- fix(check-session): harden core repository detection across git worktrees
- fix(core): restore last-sync.md core operational template

### 📚 Documentación

- docs(adrs): register ADR 005 for multi-agent parallel orchestration, deterministic goals, and worktree isolation
- docs(adrs): register ADR 004 and ADR 005 in ADR index table

## [1.7.0] — sprint-08 — 2026-09-27

### ✨ Features

- feat: <nodo-orquestacion> disk recovery plan(T-053)
- feat: deploy homepage fleet dashboard(T-051)
- feat: deploy bytebox coolify(T-050)
- feat(fleet): detect ngrok, stripe, cloudflared, supabase and sentry clis in discover-fleet
- feat: import secrets cli(T-049)
- feat: deploy infisical <nodo-orquestacion>(T-042)
- feat: deploy omniroute <nodo-inferencia>(T-048)
- feat: orca multiagent orchestration(T-041)
- feat: discover fleet cli(T-046)
- feat: sprint scout safeguard(T-045)
- feat: agnostic fleet decoupling(T-044)
- feat: fleet tool inventory(T-040)
- feat: opencode freellmapi validation(T-039)
- feat: orca readonly and gates(T-037)
- feat: deterministic scout(T-038)
- feat: remote github ssh auth(T-036)
- feat: <nodo-orquestacion> disk ports audit(T-035)
- feat(control-plane): implement Phase 1A declarative agent control plane foundation
- feat: e2e validation runbook freellmapi(T-029)
- feat: config providers ollama freellmapi(T-028)
- feat: deploy freellmapi <nodo-inferencia>(T-027)
- feat(skills): add list-hosts discovery script to remote-admin
- feat(skills): universalize and promote remote-admin to core (T-026)
- feat: promote coolify-nextjs-deploy (skill) from adama
- feat: sync assets manifest cleanup(T-025)
- feat: check session core updates detection(T-024)

### 🐛 Bug Fixes

- fix(agnostic): decouple private hosts, endpoints and IPs from skills, templates and scripts
- fix(scripts): support lowercase changelog.md in update-changelog.sh
- fix(scripts): support lowercase changelog.md in close-sprint.sh
- fix(script): allow directory recursive copy in contribute.sh for skills
- fix(sync): overwrite workflows during synchronization instead of using cp -n

### 📚 Documentación

- docs(sprint): cancel T-052 in favor of just-in-time OSS discovery with scout.sh
- docs: capture advanced homepage observability and fleet integrations idea
- docs(sprint): register task files for T-048 and T-042 and capture autonomous coordinator idea
- docs(inbox): capture OmniRoute AI gateway idea for Sprint 08
- docs(inbox): capture ideas for Infisical secrets manager and fleet tools inventory
- docs(workflows): compress session-start and sprint-planning to reduce token overhead
- docs(rules): consolidate QUE/POR QUE/TRADE-OFF and reduce token overhead
- docs(idea): register naming conventions ideas in inbox
- docs(idea): register assets manifest automation ideas in inbox
- docs(idea): register release flow redesign ideas in inbox
- docs(rules): add silent-execution rule and reduce verbose narration

### 🔧 Mantenimiento

- chore(sprint): initialize sprint-08-core with research and archive processed ideas
- chore: archive sprint-07-core [v1.6.0]
- chore: archive sprint-06-core [v1.5.0]
- chore(sprint): initialize sprint-06-core for Phase 1B
- chore: archive sprint-05-core [v1.4.0]
- chore: archive sprint-04-core [v1.3.0]
- chore: archive sprint-03-core
- chore: archive sprint-03-core

## [1.6.0] — sprint-07 — 2026-09-25

### ✨ Features

- feat(workflows): add optional DAG batch suggestions for Orca ADE in session-start and sprint-planning
- feat: orca multiagent orchestration(T-041)
- feat: discover fleet cli(T-046)
- feat: sprint scout safeguard(T-045)
- feat: agnostic fleet decoupling(T-044)
- feat: fleet tool inventory(T-040)
- feat: opencode freellmapi validation(T-039)
- feat: orca readonly and gates(T-037)
- feat: deterministic scout(T-038)
- feat: remote github ssh auth(T-036)
- feat: <nodo-orquestacion> disk ports audit(T-035)
- feat(control-plane): implement Phase 1A declarative agent control plane foundation
- feat: e2e validation runbook freellmapi(T-029)
- feat: config providers ollama freellmapi(T-028)
- feat: deploy freellmapi <nodo-inferencia>(T-027)
- feat(skills): add list-hosts discovery script to remote-admin
- feat(skills): universalize and promote remote-admin to core (T-026)
- feat: promote coolify-nextjs-deploy (skill) from adama
- feat: sync assets manifest cleanup(T-025)
- feat: check session core updates detection(T-024)
- feat: redesign roadmap sprint changelog flow (T-023)
- feat: validate sync compatibility(T-022)
- feat: agent dx improvements(T-021)
- feat: redactar adrs(T-020)

### 🐛 Bug Fixes

- fix(scripts): support lowercase changelog.md in update-changelog.sh
- fix(scripts): support lowercase changelog.md in close-sprint.sh
- fix(script): allow directory recursive copy in contribute.sh for skills
- fix(sync): overwrite workflows during synchronization instead of using cp -n
- fix(rules): add explicit criteria for QUÉ/POR QUÉ/TRADE-OFF

### ♻️ Refactoring

- refactor(rules): merge teach-while-building into caveman

### 📚 Documentación

- docs(inbox): capture OmniRoute AI gateway idea for Sprint 08
- docs(inbox): capture ideas for Infisical secrets manager and fleet tools inventory
- docs(workflows): compress session-start and sprint-planning to reduce token overhead
- docs(rules): consolidate QUE/POR QUE/TRADE-OFF and reduce token overhead
- docs(idea): register naming conventions ideas in inbox
- docs(idea): register assets manifest automation ideas in inbox
- docs(idea): register release flow redesign ideas in inbox
- docs(rules): add silent-execution rule and reduce verbose narration
- docs: adjust T-023 criteria and archive processed idea
- docs: move core-planning context to AGENTS.md, delete workflow and archive sprint-01-core
- docs: register T-024 task and update sprint-03-core
- docs: register T-023 task and initialize sprint-03-core
- docs: capture close-sprint bug in idea-inbox

### 🔧 Mantenimiento

- chore: archive sprint-06-core [v1.5.0]
- chore(sprint): initialize sprint-06-core for Phase 1B
- chore: archive sprint-05-core [v1.4.0]
- chore: archive sprint-04-core [v1.3.0]
- chore: archive sprint-03-core
- chore: archive sprint-03-core
- chore: archive sprint-02-core

## [1.5.0] — 2026-09-24
### Añadido
- **Auditoría Integral de Infraestructura en `<nodo-orquestacion>` (T-035)**:
  - Creado `scripts/agent/audit-host.sh` en `remote-admin` para diagnóstico rápido en 1 sola llamada SSH (0 tokens de inferencia).
  - Elaborado runbook exhaustivo en `docs/runbooks/disk-and-ports-audit.md` detectando 83 GB en descargas huérfanas de seedbox, 31 GB de imágenes Docker recuperables y ausencia de UFW con bypass de `DOCKER-USER`.
- **Normalización de Autenticación GitHub SSH en Servidores Remotos (T-036)**:
  - Creado `scripts/agent/check-git-remote.sh` en `remote-admin` para auditar `known_hosts` y claves públicas en servidores remotos sin exponer claves privadas.
  - Elaborado runbook en `docs/runbooks/github-ssh-setup-remote.md` con estrategia de Deploy Keys de solo lectura y aprovisionamiento determinista vía `ssh-keyscan`.
- **Prospección Determinista Pre-Código (T-038)**:
  - Creado `scripts/agent/scout.sh` para consultar repositorios en GitHub REST API, paquetes en NPM Registry y debates de arquitectura en Hacker News Algolia con coste 0 tokens de inferencia.
  - Integrado en `.agents/skills/tech-scout/SKILL.md` como paso 0 obligatorio antes de búsquedas web o Perplexity.
  - Formalizada regla pre-código en `.agents/rules/global/tool-decision-flow.md`.
- **Diagnóstico y Decision Gates de Orca (T-037)**:
  - Creado `scripts/agent/audit-orca.sh` para auditar proceso local de Orca, integridad de `orchestration.db` en modo solo lectura, y conectividad de relés remotos en `<nodo-inferencia>` y `<nodo-orquestacion>`.
  - Actualizado runbook `docs/runbooks/orca-read-only-audit.md` con el protocolo de compuertas de decisión humanas (L3) ante mutaciones.
- **Captura en Idea Inbox**:
  - Ideas registradas en `docs/idea-inbox/` para gestor de secretos autoalojado Infisical con Coolify/Hermes y para inventario activo de herramientas de la flota.

### Corregido
- Soporte para nombres de archivo `changelog.md` en minúsculas en `scripts/agent/update-changelog.sh`.

## [1.4.0] — 2026-09-24
### Añadido
- **Perfiles Declarativos de Agentes (`.agents/profiles/`)**: Registro de perfiles YAML para `coordinator`, `ops-auditor`, `developer`, `reviewer`, `marketing`, `seo` y `researcher` con definición estricta de herramientas, hosts, modelos preferidos y condiciones de escalado.
- **Registro Central (`config/agent-registry.yaml`)**: Catálogo maestro que asocia cada perfil a sus motores de ejecución (`antigravity`, `hermes`, `orca`, `opencode`) y asignación de hosts.
- **Política de Routing de Modelos (`config/routing-policy.yaml`)**: Matriz abstracta de enrutamiento por criticidad y clase de tarea (`critical_tasks`, `code_implementation`, `read_only_operations`, `marketing_and_seo`, `summaries_and_triage`, `private_data_tasks`, `general_fallback`) con fallbacks a FreeLLMAPI y Ollama local.
- **Política Global de Permisos (`.agents/rules/global/agent-permissions.md`)**: Regla de gobernanza que tipifica permisos en niveles L1 (Autonomía), L2 (Plan Aprobado) y L3 (Decision Gate Humano Obligatorio) para prevenir acciones destructivas en producción.
- **ADR 004 y Topología de Red (`docs/adrs/adr-004-agent-control-plane-architecture.md`, `docs/architecture/control-plane-topology.md`)**: Arquitectura de federación (`agent-os` core vs `hermes-vps-config` infra), asignación de roles (Hermes front door, Orca execution plane) y salvaguardas de disco.
- **Runbook de Auditoría de Orca (`docs/runbooks/orca-read-only-audit.md`)**: Procedimiento estándar de inspección no destructiva de Orca Desktop, sockets de relé remoto en VPS y base de datos relacional.
- **Suite de Validación (`tests/validate-control-plane.sh`)**: Validador no destructivo de sintaxis YAML, esquema de perfiles, consistencia de hosts y detección de secretos.
- **Endurecimiento de `.gitignore` raíz**: Bloqueo activo de variables de entorno, claves criptográficas, logs, caches, worktrees y bases de datos runtime.

---

## [1.3.0] — 2026-09-19
### Añadido
- **Skill Universal `remote-admin`**: Promovida al core (`.agents/skills/remote-admin`) para administración segura de servidores remotos vía SSH (`~/.ssh/config`), inspección de Docker y diagnóstico rápido de latencia/conectividad con el script `scripts/list-hosts.sh`.
- **Plantillas de Despliegue de FreeLLMAPI (`templates/freellmapi/`)**: Plantillas reutilizables de `docker-compose.yml`, `.env.example` y `config/freellmapi.config.json` para desplegar la pasarela de inferencia unificada con backend Ollama y proveedores gratuitos.
- **Runbook Operativo de FreeLLMAPI (`docs/runbooks/freellmapi-vps-runbook.md`)**: Guía detallada de arquitectura, binding seguro en Tailscale (`<ip-nodo-principal>:3001`), autenticación con Unified Key y ejemplos de consumo E2E (`curl`, OpenAI SDK).

### Infraestructura / Integración
- **Despliegue de FreeLLMAPI en `<nodo-inferencia>`**: Contenedor Docker configurado en `/home/ubuntu/freellmapi/`, conectado a la red compartida `<nodo>_default` con acceso directo a los modelos de Ollama (`llama3.1:8b`, `qwen2.5:7b`, `qwen2.5:3b`, `mistral-nemo:12b`) y enrutamiento automático a proveedores cloud gratuitos.

---

## [1.2.0] — 2026-06-15
### Añadido
- **Biblioteca de Detección de Stack (`detect-stack.sh`)**: Creado un componente centralizado para identificar el framework/lenguaje (Python, TypeScript, JavaScript) y exportar rutas, extensiones, patrones de complejidad y excepciones.
- **Configuración de Stack Manual (`stack.env`)**: Opción de override manual a través de `.agents/context/stack.env` para evitar falsos positivos en proyectos híbridos o con tooling mixto.
- **Gestión de `.gitignore` en la Instalación**: Creado el template `templates/.gitignore-agent-os` y modificado `install.sh` para incorporar de manera automatizada las exclusiones de archivos generados, de sincronización y del session lock en el proyecto destino.

### Modificado
- `scripts/agent/install.sh`: Modificado para verificar la existencia del marcador de Agent OS e inyectar el bloque de exclusiones de forma no destructiva si no existe.
- `scripts/agent/inventory-check.sh`: Refactorizado para usar variables y arrays dinámicos de stack, y salida limpia con código `0` en proyectos vacíos.
- `scripts/agent/generate-digest.sh`: Refactorizado para etiquetar código e indexar extensiones de forma dinámica basándose en el stack del proyecto.

---

## [1.1.0] — 2026-06-15
### Añadido
- **Flujo de Onboarding Inteligente (`sprint-inicial.md`)**: Creado como ritual exclusivo de una sola ejecución para auditar y adaptar repositorios preexistentes.
- **Marca de Onboarding (`onboarding-complete.md`)**: Implementada la generación automática de un archivo de marca al aplicar con éxito la auditoría, garantizando la idempotencia del proceso.
- **Sincronización de Workflows**: Modificado `sync.sh` para propagar de manera segura nuevos flujos y rituales globales al proyecto destino.
- **Detección Desacoplada de Actualizaciones**: Añadido aviso de commits remotos en `sync.sh` y registro de fecha de sincronización local en `.agents/context/last-sync.md`.
- **Integración en Sprint Planning**: Añadida una instrucción en `sprint-planning.md` para recomendar la sincronización si la marca local tiene más de 7 días o si no existe.

### Modificado
- `scripts/agent/audit-repo.sh`: Implementada la salvaguarda de working tree limpio, control de ambigüedad en apply, y generación del archivo de marca.
- `scripts/agent/sync.sh`: Modificado para copiar el changelog del core, escribir la fecha del último sync y comprobar silenciosamente actualizaciones en GitHub.

---

## [1.0.0] — 2026-06-12
### Añadido
- **Estructura Base de Agentes**: Directorios `.agents/rules/`, `.agents/workflows/`, `.agents/skills/`.
- **Scripts del Ciclo de Vida**:
  - `check-session.sh` y `check-sprint.sh`.
  - `close-task.sh` y `close-sprint.sh`.
  - `install.sh` y `sync.sh`.
  - `inventory-check.sh` y `update-mvp-tracker.sh`.
- **Workflows Base**: `session-start.md`, `session-close.md`, `sprint-planning.md`, `changelog.md`, `honesto.md`.

[1.50.0]: https://github.com/romensuarezr/agent-os/compare/v1.49.0...v1.50.0
[1.49.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.49.0
[1.48.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.48.0
[1.47.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.47.0
[1.46.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.46.0
[1.45.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.45.0
[1.44.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.44.0
[1.43.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.43.0
[1.42.0]: https://github.com/romensuarezr/agent-os/compare/v1.41.0...v1.42.0
[1.41.0]: https://github.com/romensuarezr/agent-os/compare/v1.40.0...v1.41.0
[1.40.0]: https://github.com/romensuarezr/agent-os/compare/v1.38.0...v1.40.0
[1.39.0]: https://github.com/romensuarezr/agent-os/compare/v1.38.0...v1.39.0
[1.38.0]: https://github.com/romensuarezr/agent-os/compare/v1.37.0...v1.38.0
[1.37.0]: https://github.com/romensuarezr/agent-os/compare/v1.36.0...v1.37.0
[1.35.0]: https://github.com/romensuarezr/agent-os/compare/v1.34.0...v1.35.0
[1.34.0]: https://github.com/romensuarezr/agent-os/compare/v1.29.0...v1.34.0
[1.33.0]: https://github.com/romensuarezr/agent-os/compare/v1.29.0...v1.33.0
[1.32.0]: https://github.com/romensuarezr/agent-os/compare/v1.29.0...v1.32.0
[1.31.0]: https://github.com/romensuarezr/agent-os/compare/v1.30.0...v1.31.0
[1.30.0]: https://github.com/romensuarezr/agent-os/compare/v1.29.0...v1.30.0
