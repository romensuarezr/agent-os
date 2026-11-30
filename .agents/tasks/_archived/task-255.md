# Task-255: Validación E2E del Flujo Completo con Workers OpenCode y Mini-Sprint Demo

## Objetivo
Ejecutar una prueba integral end-to-end del flujo completo de orquestación, deliberación y cierre mediante un mini-sprint de demostración (`mini-sprint demo`), donde las tareas de prueba sean ejecutadas por workers de OpenCode (`agent: opencode`), consensuadas y evaluadas en plan y diff por nuestro evaluador (`qa-judge`), generando la auditoría determinista de rendición de cuentas, el análisis de paralelismo y la evaluación heurística de ADRs.

## Contexto técnico
Tras implementar la rendición de cuentas ampliada (T-252), la compuerta de evaluación pre-merge de diffs (T-253) y el evaluador de memoria arquitectónica (T-254), se requiere certificar que el ciclo completo funcione de manera armónica cuando los ejecutores son workers externos de OpenCode. Se construirá un harness de prueba determinista no destructivo que simule o despache un mini-sprint de dos tareas (una en paralelo y otra dependiente), verificando que el evaluador audite el código antes del merge, detecte si hubo modificaciones forzadas y emita el veredicto final.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 48 / 2026-11-30
- **Diseño y arquitectura aprobados por**: Humano (Operador en Sprint Planning: "cambia T-255, esa tarea será una prueba del flujo completo, ejecutada por workers de opencode y consensuada y evaluada por nuesto evaluador con un mini sprint demo")
- **Decisiones e interfaces selladas**:
  - Crear `tests/test-flow-opencode.sh`:
    - Ejecuta un mini-sprint demo en un repositorio temporal o aislado.
    - Despacha workers configurados con arnés OpenCode (`agent: opencode` / `installed_clis.opencode`).
    - Somete el plan inicial de los workers a deliberación con `deliberate-plan.sh --task-id <ID>`.
    - Somete el diff de los workers a la nueva compuerta de evaluación previa al merge (`deliberate-plan.sh --diff`).
    - Verifica que el evaluador registre veredicto (`CONSENSO` o enmiendas solicitadas), rondas de discusión y valoración técnica en `T-*-raw.json`.
    - Ejecuta `close-sprint.sh` en el mini-sprint y valida que `orchestration-report.sh` muestre:
      1. Workers identificados como `opencode`.
      2. Evaluador identificado como `qa-judge` con su tier y modelo.
      3. Desglose de paralelismo (qué corrió en paralelo y qué en secuencia y por qué).
      4. Recomendación de ADR emitida por `adr-advisor.sh`.
  - Integrar la aserción en `tests/validate-control-plane.sh` para blindar el flujo E2E contra regresiones.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `tests/test-flow-opencode.sh`
- `tests/validate-control-plane.sh`
- `docs/sprints/sprint-48-demo.md`
- `scripts/agent/close-task.sh`
- `scripts/agent/lib/generate-reviewer-spec.sh`
- `scripts/agent/orchestration-report.sh`

## Skills
- `agent-os-scripts`
- `orca-cli`
- `testing-flows`

## Criterios de done
- [x] `tests/test-flow-opencode.sh` ejecutable (+x), determinista y no destructivo.
- [x] Mini-sprint demo completa el ciclo con workers OpenCode y evaluador `qa-judge`.
- [x] El evaluador audita plan y diff pre-merge, registrando enmiendas o consenso.
- [x] El reporte de orquestación final refleja fielmente los roles de OpenCode y el evaluador.
- [x] `tests/validate-control-plane.sh` integra la verificación y queda 100% verde (38/38 o 39/39).

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-30 13:13 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-255-e2e-opencode-minisprint
- [x] Lock activo: .agent-session.lock (T-255)
- [x] Sesión cerrada correctamente
