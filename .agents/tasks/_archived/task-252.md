# Task-252: Auditoría Determinista de Orquestación y Rendición de Cuentas en `orchestration-report.sh` y `close-sprint.sh`

## Objetivo
Enriquecer `scripts/agent/orchestration-report.sh` y su integración en `scripts/agent/close-sprint.sh` para emitir un desglose obligatorio de rendición de cuentas operativa a $0 tokens: quién ejecutó cada tarea (worker, arnés, modelo), quién la evaluó (rol, arnés, modelo), métricas de deliberación (veredicto, rondas, debate vs consenso directo, extracto de evaluación) y diagnóstico de paralelismo (por qué una tarea no se ejecutó en paralelo pese a tener caja disjunta).

## Contexto técnico
Actualmente `orchestration-report.sh` procesa los archivos `docs/sprints/design-decisions/T-*-raw.json`, pero únicamente extrae arnés y modelo para una tabla básica, omitiendo el rol del revisor, el veredicto, las rondas de debate y la explicación de por qué los carriles disjuntos no corrieron concurrentemente (ej. ejecución monohilo interactiva vs despacho por worktrees).

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 48 / 2026-11-30
- **Diseño y arquitectura aprobados por**: Humano (Operador en Sprint Planning)
- **Decisiones e interfaces selladas**:
  - `scripts/agent/orchestration-report.sh`:
    - Incorporar bloque de "Gobernanza y Arbitraje": columnas `ID`, `WORKER (arnés/modelo)`, `EVALUADOR (rol/arnés/modelo)`, `VEREDICTO`, `RONDAS`, `DEBATE vs CONSENSO`.
    - Incorporar sección de "Síntesis del Revisor": extracto compacto del dictamen técnico de cada tarea extraído de `T-*-raw.json`.
    - Incorporar bloque de "Análisis de Paralelismo": compara las cajas de archivos y dependencias del sprint; si hubo tareas con cajas disjuntas que se ejecutaron secuencialmente, emite el diagnóstico determinista (`MOTIVO: Ejecución monohilo en sesión interactiva sin despacho concurrente a worktrees`).
    - Mantener compatibilidad total con flag `--json` enriqueciendo el payload sin romper claves existentes.
  - `scripts/agent/close-sprint.sh`:
    - Garantizar que la invocación final de `orchestration-report.sh` emita este reporte completo como paso obligatorio y visible antes del cierre de sesión.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/orchestration-report.sh`
- `scripts/agent/close-sprint.sh`

## Skills
- `agent-os-scripts`
- `testing-flows`

## Criterios de done
- [x] `orchestration-report.sh` emite tabla completa de workers vs evaluadores con modelos y arneses.
- [x] Muestra el veredicto de deliberación, número de rondas y si hubo debate/enmiendas o consenso directo.
- [x] Diagnostica de forma determinista el grado de paralelismo y el motivo de secuenciación cuando aplique.
- [x] Salida `--json` actualizada de forma retrocompatible.
- [x] `tests/validate-control-plane.sh` permanece en verde (38/38).

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-30 13:13 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-252-orchestration-accountability
- [x] Lock activo: .agent-session.lock (T-252)
- [x] Sesión cerrada correctamente
