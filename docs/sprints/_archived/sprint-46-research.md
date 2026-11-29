# Research Sprint 46

> **Fecha**: 2026-11-29
> **Fuentes declaradas**: Mixto — Búsqueda web soberana (**SearXNG** activo, HTTP 200), prospección OSS (**scout.sh** $0 tokens) y auditoría empírica de activos internos (`scripts/agent/`, `docs/architecture/concurrency-calibration-sprint45.md`).

---

## Descubrimientos Scout (por tarea)

### T-243 — Activación Operativa de Paralelismo Controlado ($C=2$) en Orquestación y Sesión
- **Query ejecutada**: `bash scripts/agent/scout.sh "git worktree concurrent orchestration"`
- **Alternativas OSS detectadas**:
  - `tumf/conflux` (29⭐ | Sin licencia): Orquestador paralelo spec-driven.
  - `snehith01001110/ISO-Framework` (13⭐ | Apache-2.0): Librería Rust para ciclo de vida de Git worktrees.
  - `andrewhathaway/ag.sh` (6⭐ | MIT): CLI ligera para múltiples agentes en worktrees paralelos.
  - `pi-crew` (npm v0.11.59): Extensión Pi para equipos coordinados y worktrees.
- **Decisión**: **Desarrollo/extensión a medida justificada** sobre nuestra infraestructura ya probada (`scripts/agent/worktree-dispatch.sh`, `scripts/agent/worktree-merge.sh`, `scripts/agent/orca-orchestrate.sh`), dado que no existen librerías consolidadas ≥500⭐ que reemplacen nuestro plano de control declarativo.

### T-244 — Remediación de Hallazgos del Revisor Adversarial en `design-digest.sh`, `security-scan.sh` y `verify-goal.sh`
- **Query ejecutada**: `bash scripts/agent/inventory-check.sh "design-digest verify-goal security-scan deliberate-plan"` (alcance interno sobre scripts del core).
- **Alternativas OSS detectadas**: No aplica (remediación interna de bugs y contratos detectados empíricamente por `deliberate-plan.sh --diff` con `gemini-4-hydrogen-medium`).
- **Decisión**: **Desarrollo a medida justificado** al tratarse de correcciones puntuales en scripts propietarios del core.

### T-245 — Auditoría Dinámica de UIs Públicas con Playwright & axe-core (`ui-dynamic-audit.sh`)
- **Query ejecutada**: `bash scripts/agent/scout.sh "playwright axe-core accessibility"`
- **Alternativas OSS detectadas**:
  - `@axe-core/playwright` (npm v4.14.1, Deque Systems): Paquete oficial para inyectar y analizar páginas web WCAG con `axe-core` dentro de Playwright.
  - `axe-core` (npm v4.14.1): Motor estándar de análisis de accesibilidad web.
  - `abhinaba-ghosh/axe-playwright` (234⭐ | MIT): Comandos auxiliares sobre Playwright.
- **Decisión**: **Adopción de estándar OSS consolidado (`@axe-core/playwright` + `playwright`)** invocado de forma opcional/degradable (`SKIP` explícito si no están instalados) desde un wrapper CLI determinista `scripts/agent/ui-dynamic-audit.sh` con salida JSON uniforme.

### T-246 — Aislamiento de Workers en Contenedor No-Root y Bloque F (Storyboard Gate & Datos Estructurados GEO)
- **Query ejecutada**: `bash scripts/agent/scout.sh "docker worker sandbox non-root"`
- **Alternativas OSS detectadas**:
  - `pi-roundtable-sandbox` (npm v0.53.6), `@paperclipai/plugin-cloudflare-sandbox` (v2026.1117.0) — plugins específicos de otros runtimes sin ≥500⭐ ni compatibilidad agnóstica.
- **Decisión**: **Plantillas declarativas a medida justificadas** (`Dockerfile` + `docker-compose.worker.yml` endurecidos bajo `agent-sandbox.md`) y plantillas/reglas del Bloque F (`media-storyboard-gate.md`, `web-structured-data.md`).

### T-247 — Deduplicación de Inbox en `check-tooling-updates.sh`, Validación Integral y Cierre de Sprint 46
- **Query ejecutada**: `bash scripts/agent/inventory-check.sh "check-tooling-updates archived deduplicate inbox"`
- **Alternativas OSS detectadas**: No aplica (bug interno detectado en Paso 1c durante el planning de Sprint 46 + extensión de `tests/validate-control-plane.sh`).
- **Decisión**: **Desarrollo a medida justificado**.

---

## Investigación Técnica y Fuentes

### T-243 — Activación Operativa de Paralelismo Controlado ($C=2$)
> Fuente: Activos internos inspeccionados (`docs/architecture/concurrency-calibration-sprint45.md`, `scripts/agent/worktree-dispatch.sh`, `scripts/agent/worktree-merge.sh`)
> Nota: Investigación web externa no requerida: calibración y comportamiento validados empíricamente.

- **Evidencia y diagnóstico interno**:
  - La batería `T-240` (`N=10`, `C=2` con Hydrogen) arrojó veredicto **GO** (`P95=9.93s < 45s`, `Tier 1=100%`, `0` terminales huérfanas).
  - En el ensayo en vivo de worktrees paralelos ($C=2$) ejecutado durante este planning:
    - `worktree-dispatch.sh` aprovisionó dos worktrees concurrentes sin colisión (`D1=0, D2=0`).
    - Al integrar ambos carriles de vuelta a la rama troncal con `worktree-merge.sh`, el primer carril entra en `fast-forward`, pero el segundo falla en `fast-forward` porque `HEAD` ya avanzó tras el primer merge — requiriendo `--strategy no-ff` o auto-rebase controlado cuando las cajas son disjuntas.
- **Adaptación requerida**:
  - Fijar `max_concurrent_workers: 2` en `.agents/config/orchestration-playbooks.yaml` y validar tope `--max-concurrency` en `worktree-dispatch.sh` / `orca-orchestrate.sh`.
  - Habilitar estrategia segura de integración multi-carril en `worktree-merge.sh` (auto-reintento con `--no-ff` o `rebase` controlado sobre ramas disjuntas cuando `fast-forward` no aplica).
  - Documentar el protocolo de carriles paralelos en `.agents/workflows/session-start.md`.

### T-244 — Remediación de Hallazgos del Revisor Adversarial (`--diff`)
> Fuente: Activos internos inspeccionados (`scripts/agent/design-digest.sh`, `scripts/agent/close-task.sh:222-240`, `scripts/agent/verify-goal.sh:325-350`, `scripts/agent/security-scan.sh`, `scripts/agent/deliberate-plan.sh`)
> Nota: Investigación web externa no requerida: hallazgos obtenidos directamente de la ejecución de `deliberate-plan.sh --diff` con `gemini-4-hydrogen-medium` durante la verificación de T-239.

- **Hallazgos empíricos confirmados**:
  1. **`design-digest.sh` / `close-task.sh`**: `close-task.sh` invoca `design-digest.sh` *antes* de `git commit`, mientras que `design-digest.sh:222` consulta `git diff --name-only HEAD~1` y `git log -1`. Consecuencia verificada en `docs/sprints/design-decisions/T-239-digest.md`: el digest de T-239 absorbió el mensaje de cierre y lista de archivos de T-241. Solución: soportar `--staged` / leer `git diff --cached --name-only` y recibir `--commit-msg` desde `close-task.sh`.
  2. **`verify-goal.sh`**: La variable `SECURITY_PASS=false` calculada en el paso 4b no está conectada a la Sección 5 de determinación de veredicto final, dejando los hallazgos de `security-scan.sh` como advertencia silenciosa no bloqueante.
  3. **`security-scan.sh`**: En modo `--diff`, si el diff no incluye archivos de código, `files_to_scan` queda vacío y cae en `if not files_to_scan:`, escaneando todo `target_path`. Además, `semgrep`/`osv-scanner` solo verifican existencia en `$PATH` sin ejecutarse, `process.env.NEXT_PUBLIC_*SECRET*` en TS/JS requiere cobertura junto a `.env`, y errores de uso devuelven `64` en vez de `2`.
  4. **`deliberate-plan.sh --diff`**: Sin `--plan` explícito, toma el archivo residual `.agents/context/plan-draft.md` aunque pertenezca a una tarea anterior (ej. T-237 al auditar T-239). Debe validar correspondencia de `task_id` o resolver automáticamente `.agents/tasks/task-<NUM>.md` / `_archived/task-<NUM>.md`.

### T-245 — Auditoría Dinámica de UIs Públicas con Playwright & `@axe-core/playwright`
> Fuente: **SearXNG** (consulta soberana ejecutada 2026-11-29)

- **Query ejecutada**: `bash scripts/agent/lib/searxng-client.sh --query "axe-core playwright headless accessibility CLI json"`
- **Resultados y URLs relevantes**:
  - [Accessibility testing - Playwright](https://playwright.dev/docs/accessibility-testing) — Documentación oficial del patrón `new AxeBuilder({ page }).analyze()` con `@axe-core/playwright` para inspección automática WCAG A/AA.
  - [GitHub - JustasMonkev/mcp-accessibility-scanner](https://github.com/JustasMonkev/mcp-accessibility-scanner) — Patrón de auditoría Playwright + `axe-core` con salida estructurada JSON y control de loopback/headless.
  - [Automate WCAG Checks with Playwright and Axe-Core - Medium](https://medium.com/@shukla.akhilesh1311/accessibility-unleashed-automate-wcag-checks-with-playwright-and-axe-core-842c80ec4fd1) — Integración en pipelines CI/CD con reporte JSON determinista por severidad (`critical`, `serious`, `moderate`, `minor`).
- **Patrón adoptado**: Wrapper CLI `scripts/agent/ui-dynamic-audit.sh` (`--url`, `--json`, `--strict`, `--timeout`, `--help`) que invoca Playwright + `@axe-core/playwright` vía Node efímero cuando están disponibles en el proyecto/entorno, y degrada explícitamente con estado `SKIP` (`exit 0`, nunca falso `PASS`) si faltan dependencias headless o conectividad hacia la URL objetivo.

### T-246 — Aislamiento de Workers en Contenedor No-Root y Bloque F
> Fuente: **SearXNG** (consulta soberana ejecutada 2026-11-29) + `.agents/rules/global/agent-sandbox.md`

- **Query ejecutada**: `bash scripts/agent/lib/searxng-client.sh --query "docker container sandbox non-root cap_drop read_only"`
- **Resultados y URLs relevantes**:
  - [Run Untrusted Code Safely with Rootless Docker and gVisor](https://www.sitepoint.com/isolate-untrusted-code-rootless-docker-gvisor/) — Combinación estándar de `read_only: true`, `cap_drop: ALL`, `no-new-privileges` y UID no-root dentro del namespace.
  - [Secure OpenClaw MCP Servers with Docker Sandboxing](https://openclawmcp.com/blog/secure-openclaw-mcp-servers-docker-sandboxing.html) — Plantilla práctica `user: "1000:1000"`, `read_only: true`, `cap_drop: ALL` y volúmenes `tmpfs` acotados para agentes MCP/workers.
  - [Container Privilege Escalation Vulnerabilities Explained](https://www.aikido.dev/blog/container-privilege-escalation) — Hardening contra escalada con `--security-opt=no-new-privileges`, `--pids-limit` y redes aisladas.
- **Patrón adoptado**: Plantillas en `templates/docker/worker-sandbox.Dockerfile` (usuario UID 10001 no-root) y `templates/docker/docker-compose.worker.yml` (`read_only: true`, `cap_drop: [ALL]`, `security_opt: [no-new-privileges:true]`, `tmpfs: [/tmp:size=128M,noexec,nosuid]`, límites de memoria/PIDs), junto con `templates/workflows/media-storyboard-gate.md` y `.agents/rules/global/web-structured-data.md` (Bloque F de `roadmap.md`).

### T-247 — Deduplicación de Inbox en `check-tooling-updates.sh` y Validación Integral
> Fuente: Activos internos inspeccionados (`scripts/agent/check-tooling-updates.sh`, `tests/validate-control-plane.sh`, `docs/idea-inbox/_archived/`)
> Nota: Investigación web externa no requerida: falla reproducida durante el Paso 1c de este planning.

- **Evidencia interna**: Al ejecutar `bash scripts/agent/check-tooling-updates.sh --generate-inbox` en el Paso 1c tras T-242, el script regeneró `2026-11-29-hermes-v0.23.5.md` y `2026-11-29-infisical-v0.45.15.md` en `docs/idea-inbox/` porque solo comprueba la carpeta activa `docs/idea-inbox/` sin verificar si el borrador exacto (`*-<tool>-v<version>.md`) ya fue procesado y archivado en `docs/idea-inbox/_archived/`.
- **Adaptación requerida**: Comprobar tanto `docs/idea-inbox/` como `docs/idea-inbox/_archived/` antes de emitir borradores repetidos para una misma `(tool, version)`, agregar tests unitarios/de regresión en `tests/validate-control-plane.sh` cubriendo T-243..T-247, sanear `roadmap.md` y cerrar el Sprint 46.
