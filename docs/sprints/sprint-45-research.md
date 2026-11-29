# Research Sprint 45
> Fecha: 2026-11-29
> Fuente: Mixta — Investigación autónoma SearXNG + Prospección OSS (`scout.sh`) + Auditoría de activos internos de Agent OS
> Estado: 100% Desatendido (SearXNG activo en flota HTTP 200)

---

## Descubrimientos Scout (por tarea)

### T-238: Evolución del Revisor (`deliberate-plan.sh` + `routing-policy.yaml`): Hydrogen por defecto y revisión adversarial sobre `git diff`
- **Activo interno inspeccionado**: `scripts/agent/deliberate-plan.sh:473-526,704-705`, `.agents/config/routing-policy.yaml:83-103`, `agy models` (`gemini-4-hydrogen-low|medium|high|xhigh`), `docs/sprints/design-decisions/T-*-raw.json`.
- **Alternativa OSS**: Implementación nativa sobre `agy --model` y `deliberate-plan.sh` (patrón *Post-Implementation Diff Review* identificado en SearXNG).
- **Dictamen**: Desarrollo a medida justificado; cero dependencias nuevas, mejora directa del motor de deliberación existente.

### T-239: Seguridad para código/UI pública (`security-scan.sh`) y *Deterministic Harness Hooks* en `verify-goal.sh` / `close-task.sh`
- **Consultas ejecutadas**: `bash scripts/agent/scout.sh "semgrep"`, `bash scripts/agent/scout.sh "gitleaks"`, `bash scripts/agent/scout.sh "osv-scanner"`.
- **Alternativas OSS detectadas**:
  - `semgrep/semgrep` (18060⭐ | LGPL-2.1): Análisis estático semántico multilenguaje (https://github.com/semgrep/semgrep).
  - `gitleaks/gitleaks` (31420⭐ | MIT): Detección de credenciales y secretos en repositorios git (https://github.com/gitleaks/gitleaks).
  - `google/osv-scanner` (11655⭐ | Apache-2.0): Escáner de vulnerabilidades en lockfiles contra osv.dev (https://github.com/google/osv-scanner).
- **Dictamen**: Híbrido justificado. Crear `scripts/agent/security-scan.sh` con reglas deterministas zero-dependency (XSS sinks, fugas `NEXT_PUBLIC_*`/`VITE_*`, Server Actions/API sin auth/validación, dureza real de CSP) + invocación opcional automática a `semgrep`/`gitleaks`/`osv-scanner` si están en `$PATH`, y cablearlo como hook obligatorio en `verify-goal.sh` y `close-task.sh`.

### T-240: Piloto de reapertura del Gate de Paralelismo de Workers (`C=2` worktrees con Orca + Hydrogen)
- **Activo interno inspeccionado**: `docs/sprints/_archived/sprint-25-parallel-pilot-report.md`, `scripts/agent/worktree-dispatch.sh`, `scripts/agent/worktree-merge.sh`, `scripts/agent/lib/orca-reactive-wait.sh`.
- **Dictamen**: Calibración empírica interna sin dependencias externas sobre el Gate T-140 (`P95 < 45s`, `Max < 60s`, `Tier 1 >= 95%`, `0` terminales huérfanas).

### T-241: Saneamiento integral de bugs detectados del Harness (`close-task.sh`, `inventory-check.sh`, `generate-digest.sh`, docs)
- **Activos internos inspeccionados**: `scripts/agent/close-task.sh:183-194`, `scripts/agent/inventory-check.sh:163-191`, `scripts/agent/generate-digest.sh:111-120`, `scripts/agent/lib/detect-stack.sh:540`, `AGENTS.md:186`, `.agents/workflows/sprint-planning.md:472`.
- **Dictamen**: Corrección interna pura; sin dependencias externas.

### T-242: Homologación de tooling (`hermes v0.23.5`, `infisical v0.45.15`) y validación integral del Control Plane (`38/38`)
- **Sonda determinista**: `bash scripts/agent/check-tooling-updates.sh --generate-inbox`.
- **Herramientas con actualización**: `hermes` (`0.23.3 -> 0.23.5`, GitHub) e `infisical` (`0.45.14 -> 0.45.15`, npm).
- **Dictamen**: Homologación determinista y verificación completa con `tests/validate-control-plane.sh`.

### Diferidas a Sprint 46 (con Scout previo registrado)
- **Verificación dinámica HTTP (`--url`) y smoke UI/a11y con `@axe-core/playwright` (v4.14.1, npm)**: Detectado con `scout.sh "nextjs security headers csp audit playwright axe-core"`. Diferido a Sprint 46 por tope de 5 tareas por sprint y requisito de runtime Playwright no zero-dependency.
- **Sandboxing de contenedor por worker y Eval Harness de regresión del Revisor**: Diferido a Sprint 46 a la espera del dictamen `GO`/`NO-GO` de `T-240` y estabilización de `T-238`.

---

## Investigación Técnica y Fuentes

### T-238 & T-239 & T-241 — Revisión adversarial, *Harness Hooks*, Seguridad UI Pública y OWASP ASI
- **Queries ejecutadas en SearXNG**:
  - `"AI coding agents autonomous orchestration security guardrails 2026 best practices"`
  - `"coding agent harness verification loop deterministic checks hooks 2026"`
  - `"AI coding agents sandboxed execution verification loop SWE-agent OpenHands Claude Code hooks 2026"`
  - `"Next.js public UI security audit checklist SAST secrets XSS server actions 2026"`
- **Fuentes reales consultadas**:
  - [Graph, Harnesses and Loop Engineering Explained - Codacy](https://blog.codacy.com/graph-harnesses-and-loop-engineering-explained)
  - [Harness engineering for coding agent users - Martin Fowler](https://martinfowler.com/articles/harness-engineering.html)
  - [Harness Engineering: What We Learnt Building AI Agents - Winder.AI](https://winder.ai/harness-engineering/)
  - [AI Agent Risks & Guardrails: 2026 Enterprise Security Guide - Atlan](https://atlan.com/know/ai-agent-risks-guardrails/)
  - [DRAFT-agentic-ai-security-best-practices-guide.md - GitHub AAIF](https://github.com/aaif/wg-security-and-privacy/blob/main/deliverables/DRAFT-agentic-ai-security-best-practices-guide.md)
  - [AI Agent Security: Risks, Controls, and Best Practices - Checkmarx](https://checkmarx.com/learn/ai-security/ai-agent-security-risks-controls-and-best-practices/)
  - [Security in React & Next.js: 2026 Engineering Guide | Mahsa Mohajer](https://mahsamohajer.com/security)
  - [AI Code Audit Checklist for 2026 - Atrix AI](https://atrix.dev/en/blog/ai-code-audit-checklist)
  - [How to think about data security in Next.js](https://nextjs.org/docs/app/guides/data-security)
  - [Vibe Coding Security Checklist: 12 Checks to Secure Your App](https://aryanpariyar.com.np/blog/how-to-secure-vibe-coded-app)
  - [Secure Code Review Checklist (2026) - Safeguard.sh](https://safeguard.sh/resources/blog/secure-code-review-checklist)
- **Evidencia empírica interna**:
  - De 104 registros `docs/sprints/design-decisions/T-*-raw.json`: **80 `CONSENSO` (100% en Ronda 1, 0 objeciones)**, **24 `SIN_REVISOR`**, **0 `REVISADO_CON_CAMBIOS` / `ESCALADO_A_HUMANO` / `RECHAZADO`**.
  - `agy models` expone `gemini-4-hydrogen-low`, `gemini-4-hydrogen-medium`, `gemini-4-hydrogen-high`, `gemini-4-hydrogen-xhigh`, pero `deliberate-plan.sh:704-705` no pasa `--model` y usa `--effort low`.
  - `.agents/skills/web-compliance/templates/security-headers.snippet.ts:57` contiene `'unsafe-eval' 'unsafe-inline'` en `script-src`.
  - `scripts/agent/close-task.sh:187` no reescribe enlaces con prefijo `file:///` (observado en `docs/sprints/_archived/sprint-44.md`).
  - `scripts/agent/inventory-check.sh:163` aplica `HOT_FOLDER_REGEX` sobre rutas absolutas y dispara `generate-digest.sh:116`, que envía `POST` externo a `gitingest.com` con el alias SSH del remoto `origin`.

### T-240 — Reapertura de Paralelismo (`C=2`)
- **Activo interno inspeccionado**: `docs/sprints/_archived/sprint-25-parallel-pilot-report.md` (Tanda 2 `NO-GO`: P95=63.28s, Tier 1=0%, 0 terminales huérfanas).
- **Decisión técnica**: Re-calibrar batería `C=2` sobre la nueva arquitectura reactiva (`orca-reactive-wait.sh`, Orca v1.4.282 + Hydrogen/cloud sin pasarela monohilo local saturable) para decidir objetivamente `GO` vs `NO-GO`.

### T-242 — Tooling & Control Plane
- **Activos internos inspeccionados**: `docs/idea-inbox/2026-11-29-hermes-v0.23.5.md`, `docs/idea-inbox/2026-11-29-infisical-v0.45.15.md`, `tests/validate-control-plane.sh` (38/38 checks).
