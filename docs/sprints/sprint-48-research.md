# Sprint 48 — Investigación Técnica y Fuentes

> **Fecha**: 2026-11-30  
> **Fuentes**: Búsqueda Web Soberana (SearXNG de flota), Activos Internos del Core (`scripts/agent/orchestration-report.sh`, `scripts/agent/deliberate-plan.sh`, `.agents/skills/adr-decision-recorder/SKILL.md`) y Sonda Determinista de Flota.

---

## Descubrimientos Scout (por tarea)

### T-252: Auditoría Determinista de Orquestación y Rendición de Cuentas
- **Ecosistema evaluado**: `@oxagen/cli` (v5.5.1-634 - Governance & Spend Audit), OpenTelemetry B3 (`@opentelemetry/propagator-b3`).
- **Decisión**: *Desarrollo a medida justificado*. El core de `agent-os` opera bajo el principio de $0 tokens y scripts bash/python embebidos sin dependencias externas pesadas ni telemetría SaaS. Se extiende `orchestration-report.sh` para consumir los registros ya existentes en `docs/sprints/design-decisions/T-*-raw.json`.

### T-253: Compuerta de Evaluación Pre-Merge de Diff (`deliberate-plan.sh --diff`)
- **Ecosistema evaluado**: Patrón de "Team of Rivals" / GADR (dos compuertas: plan vs diff).
- **Decisión**: *Desarrollo a medida justificado*. `deliberate-plan.sh` ya expone el flag `--diff <TARGET>`, pero no estaba cableado en `close-task.sh` antes de mover refs git.

### T-254: Heurística y Rol Evaluador de Memoria Arquitectónica (ADR & Doc Advisor)
- **Ecosistema evaluado**: `AgenticAKM` (Agentic Architecture Knowledge Management) y `GADR` (Gathering Architecture Decision Records).
- **Decisión**: *Desarrollo a medida justificado*. Implementación determinista de `scripts/agent/adr-advisor.sh` que inspecciona los digests del sprint en busca de disparadores objetivos (nuevos CLIs, cambios en `fleet.yaml`, breaking changes en scripts) y activa la skill `adr-decision-recorder`.

### T-255: Validación E2E del Flujo Completo con Workers OpenCode y Mini-Sprint Demo
- **Ecosistema evaluado**: `Orca ADE / OpenCode dispatch` y tests deterministas de orquestación E2E (`tests/validate-control-plane.sh` Check 36 y 37).
- **Decisión**: *Desarrollo a medida justificado*. Construir un harness no destructivo (`tests/test-flow-opencode.sh`) que ejecute un mini-sprint de dos tareas despachando workers OpenCode, sometiéndolos al evaluador (`qa-judge`) para plan y diff pre-merge, y certificando el reporte de rendición de cuentas, paralelismo y ADRs.

---

## Investigación Técnica y Fuentes

### T-252: Auditoría Determinista de Orquestación y Rendición de Cuentas
- **Query SearXNG**: `multi agent orchestration execution telemetry audit report consensus`
- **Fuentes relevantes**:
  - [Multi-Agent AI Systems: Orchestration, Collaboration & Control](https://medium.com/@amitkharche/multi-agent-ai-systems-orchestration-collaboration-control-f9d9fa276f3b)
  - [Choose a multi-agent pattern - Strands Agents](https://strandsagents.com/docs/user-guide/sdk/multi-agent/multi-agent-patterns/)
  - [What Is Multi-Agent Orchestration? Patterns, State, and Failure](https://www.swarms.ai/blog/what-is-multi-agent-orchestration)
  - [If You Want Coherence, Orchestrate a Team of Rivals: Multi-Agent AI](https://arxiv.org/html/2601.14351v1)
- **Patrón adoptado**: "Run Record Integral": Cada corrida de orquestación debe reportar de forma consolidada no solo qué tareas se completaron, sino el desglose de roles (worker ejecutor vs juez/evaluador), el modelo utilizado en cada extremo, el veredicto del arbitraje (`CONSENSO` vs enmiendas), y un diagnóstico explícito de por qué las tareas no corrieron en paralelo (ej. contención de recursos, monohilo en CLI o restricciones de DAG).

### T-253: Compuerta de Evaluación Pre-Merge de Diff en Cierre de Tareas
- **Activo interno inspeccionado**: `scripts/agent/deliberate-plan.sh:220-290` y `scripts/agent/close-task.sh:50-130`.
- **Patrón extraído**: `deliberate-plan.sh` dispone de la opción `--diff <TARGET>`, diseñada para alimentar al revisor (Antigravity Tier 1 o degradación local) con el diff unificado del commit o del branch respecto a base.
- **Adaptación requerida**: En `close-task.sh`, antes de archivar el task file y generar el commit, ejecutar una llamada previa a `deliberate-plan.sh --diff HEAD~1` (o diff staged). Si el evaluador detecta anomalías fuera de la caja de archivos autorizada o regresiones, suspende el cierre emitiendo un veredicto de bloqueo.

### T-254: Heurística y Rol Evaluador de Memoria Arquitectónica (ADR & Doc Advisor)
- **Query SearXNG**: `architecture decision records automatic generation agent workflow ADR heuristics`
- **Fuentes relevantes**:
  - [Evaluating Context Strategies for Automated ADR Generation Using LLMs](https://arxiv.org/html/2604.03826v2)
  - [AgenticAKM : Enroute to Agentic Architecture Knowledge Management](https://dl.acm.org/doi/10.1145/3828546)
  - [ADRs for Coding Agents: Architectural Context, Optimized](https://actualai.dev/blog/adrs-for-coding-agents)
- **Patrón adoptado**: "ADR Trigger Heuristics": No saturar el repositorio creando ADRs triviales para cada refactor, sino evaluar mediante heurísticas objetivas si el sprint tocó: (a) topología de nodos o servicios en `fleet.yaml`, (b) incorporación de nuevos clientes/servicios soberanos (ej. ByteBox), (c) cambios en políticas de gobernanza o seguridad. Si se cumple alguna, `adr-advisor.sh` genera la propuesta de ADR estructurada y la presenta al operador para su aprobación vinculante.

### T-255: Homologación de Stack y Sonda de Flota
- **Activo interno inspeccionado**: `scripts/agent/check-tooling-updates.sh:100-140` y `.agents/config/fleet.example.yaml:20-40`.
- **Adaptación requerida**: Elevar las versiones declaradas en `fleet.example.yaml` para OpenCode (`v2.4.2` → `v2.4.3`) y Orca (`v1.4.282` → `v1.4.283`), reflejando paridad con la sonda del ecosistema.
