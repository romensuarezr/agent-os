# Task-284: CI que corre todas las suites + tests de comportamiento de security-scan y del gate plan-en-base

## Objetivo

Cerrar los críticos 7 y 8 de la auditoría del PR #40: CI deja de correr 2 de ~20
suites y pasa a descubrir y ejecutar todas las de `tests/` y `tests/ops/`,
incluyendo el test de comportamiento de `security-scan.sh` (T-257, hoy fuera de
CI — la causa del merge incompleto del #37) y el del gate plan-en-base (T-281).

## Contexto técnico

- `.github/workflows/agent-os-hygiene.yml`: corre `bash -n`, escaneo acotado,
  `tests/test-opencode-dispatch.sh` y `tests/validate-control-plane.sh`. Fuera:
  resto de `tests/test-*.sh` y todo `tests/ops/`.
- `tests/test-security-scan.sh` (T-257) existe con fixtures rojo→verde pero CI no
  lo ejecuta.
- Inventario actual: `tests/test-*.sh` (6), `tests/validate-control-plane.sh`,
  `tests/ops/` con `test_*.py` (7) y `test_*.sh` (3, aprox.).

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 54 / 2026-12-15 («A, aprobado», Régimen A)
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Descubrimiento determinista en CI: enumerar `tests/test-*.sh`,
    `tests/ops/test_*.sh`, `tests/ops/test_*.py` (vía `python3 -m pytest` o
    runner directo declarado) y `tests/validate-control-plane.sh`; cada suite en
    su propio paso con nombre, sin `continue-on-error`.
  - Guardia anti-omisión: un paso/checker lista las suites descubiertas y falla si
    alguna no se ejecutó; una suite nueva no listada rompe CI hasta cubrirla.
  - ¿Exclusiones? Solo con motivo declarado en el workflow y en el informe de la
    tarea (p. ej. suites que exigen red/servicios): nunca silenciosas.
  - Incluir explícitamente `tests/test-security-scan.sh` y el test del gate
    plan-en-base creado en T-281.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `.github/workflows/agent-os-hygiene.yml`
- `tests/validate-control-plane.sh` (solo si registra la guardia anti-omisión)
- `changelog.md`
- `.agents/tasks/task-284.md`

## Dependencias

- **Dependencias**: T-281

## Criterios de done

- [ ] CI enumera y ejecuta todas las suites de `tests/` y `tests/ops/` (salida literal).
- [ ] Suite nueva sin ejecutar → CI en rojo (guardia anti-omisión testeada).
- [ ] `tests/test-security-scan.sh` corre en CI y puede tumbar el job en rojo.
- [ ] El test del gate plan-en-base de T-281 corre en CI.
- [ ] Toda exclusión, si existe, lleva motivo declarado en el workflow.
- [ ] Sin regresiones: job completo en verde en el PR de la tarea.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING — 2026-12-15, «A, aprobado»
- [ ] Deliberación técnica (`deliberate-plan.sh`) — la ejecuta el coordinador en el despacho
