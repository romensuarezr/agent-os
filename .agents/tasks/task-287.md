# Task-287: Revisor y cierre no autoaprobables

## Objetivo

Impedir la autoaprobación y eludir controles en `deliberate-plan.sh`,
`close-task.sh` y `close-sprint.sh`. Restringir mocks e inyecciones de binarios
a un modo de test estricto y registrado. Asegurar que `close-task.sh` verifique
el dictamen del juez antes de marcar `✅`, prohíba `git add -A` ciego, y que
`SIN_REVISOR` bloquee el cierre desatendido.

## Contexto técnico

- Puntos ciegos C3 y C10 del Issue #52.
- `deliberate-plan.sh`: `--mock` e inyecciones de binarios (`AGY_BIN_OVERRIDE`, etc.) utilizables en producción sin guarda de test-mode.
- `close-task.sh`: marca `✅` con sed antes de validar; `SIN_REVISOR` permite cerrar; `git add -A` indiscriminado.
- `close-sprint.sh`: `FORCE=1` archiva tareas incompletas sin trazabilidad en mensaje.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - `deliberate-plan.sh`: `--mock` y overrides fallan de inmediato salvo con `AGENT_OS_TEST_MODE=1` registrado.
  - Veredicto `SIN_REVISOR` bloquea `close-task.sh` en régimen desatendido (requiere parada a humano).
  - `close-task.sh`: marca `✅` únicamente tras confirmar juez `PASS`; stagea solo los archivos declarados en la caja del task file.
  - `close-sprint.sh`: `FORCE=1` exige justificación explícita y se asienta en el commit.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/deliberate-plan.sh`
- `scripts/agent/close-task.sh`
- `scripts/agent/close-sprint.sh`
- `tests/test-deliberate-plan.sh`
- `.agents/tasks/task-287.md`

## Dependencias

- **Dependencias**: T-286

## Criterios de done

- [x] `deliberate-plan.sh` rechaza mocks y binarios arbitrarios fuera de test-mode registrado.
- [x] `close-task.sh` aborta ante `SIN_REVISOR` en modo desatendido.
- [x] `close-task.sh` valida que el juez retorne `PASS` antes de modificar el archivo de tarea.
- [x] `close-task.sh` limita `git add` a la caja de archivos declarada en el task file.
- [x] `close-sprint.sh` documenta el uso de `FORCE=1` en el commit y en el archivo.
- [x] Suite de pruebas en `tests/test-deliberate-plan.sh` verifica las restricciones en rojo→verde.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [x] Deliberación técnica (`deliberate-plan.sh`)

## Cierre

Cerrada el 2026-12-16 con aprobación explícita del operador (parada a humana registrada). Deliberación: SIN_REVISOR (fallback seguro, sin revisor disponible en máquina); override operador registrado en commit `3cb610b`. No se creó bypass nuevo; el mecanismo formal de registro de bypasses queda para T-289.
