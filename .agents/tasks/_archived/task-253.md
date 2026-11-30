# Task-253: Compuerta de Evaluación Pre-Merge de Diff (`deliberate-plan.sh --diff`) en Cierre de Tareas

## Objetivo
Implementar una compuerta determinista de revisión de código previa al merge en `scripts/agent/close-task.sh` utilizando `scripts/agent/deliberate-plan.sh --diff`, asegurando que el evaluador audite el diff real de la tarea contra la caja de archivos autorizada antes de consolidar cambios.

## Contexto técnico
El flujo actual realiza deliberación sobre el plan (`plan-draft.md`) en la Fase 3, pero al momento del cierre (`close-task.sh`), el diff resultante solo se empaqueta en `design-digest.sh` sin someterse a una compuerta activa de aprobación previa al commit y merge. La opción `--diff` ya existe en `deliberate-plan.sh`, pero carecía de cableado operativo en el cierre.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 48 / 2026-11-30
- **Diseño y arquitectura aprobados por**: Humano (Operador en Sprint Planning)
- **Decisiones e interfaces selladas**:
  - `scripts/agent/close-task.sh`:
    - Incorporar invocación de `deliberate-plan.sh --diff HEAD~1` (o diff de cambios staged/cometidos en la rama de tarea).
    - Evaluar si el revisor emite `CONSENSO` o si exige correcciones.
    - Soporte de flag `--skip-diff-review` para emergencias o tareas puramente documentales.
    - Persistir el veredicto del diff en `docs/sprints/design-decisions/T-XXX-raw.json` (`diff_audited: true`, `diff_verdict: ...`).
  - `scripts/agent/deliberate-plan.sh`:
    - Refinar la evaluación del diff para verificar que ningún archivo modificado exceda la `Caja de archivos` del task file.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/close-task.sh`
- `scripts/agent/deliberate-plan.sh`
- `tests/validate-control-plane.sh`

## Skills
- `agent-os-scripts`
- `testing-flows`

## Criterios de done
- [x] `close-task.sh` ejecuta la compuerta de evaluación de diff antes del commit definitivo.
- [x] Bloquea el cierre si el diff viola la caja de archivos o si el evaluador rechaza el cambio.
- [x] Registra `diff_audited: true` y el veredicto del diff en `T-*-raw.json`.
- [x] Soporta `--skip-diff-review` para saltar la compuerta en situaciones excepcionales.
- [x] Pruebas del control plane verifican el correcto funcionamiento de la compuerta.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-30 13:13 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-253-premerge-diff-gate
- [x] Lock activo: .agent-session.lock (T-253)
- [x] Sesión cerrada correctamente
