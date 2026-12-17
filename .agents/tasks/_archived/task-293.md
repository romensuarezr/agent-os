# Task-293: Release determinista: rango validado, deduplicación y target por SHA

## Objetivo

Corregir la generación de notas de versión y etiquetado de releases en
`update-changelog.sh`, `close-sprint.sh` y `promote-to-main.sh`. Validar que el rango
de commits sea coherente y no arrastre histórico congelado, deduplicar notas por asunto
de commit, y exigir que `gh release create` apunte estrictamente al SHA de
`origin/main`.

## Contexto técnico

- Sección de Release v1.49.0 del Issue #52.
- `update-changelog.sh`: cálculo de rango fail-open desde tags congelados; notas duplicadas por commits gemelos.
- `close-sprint.sh` y `promote-to-main.sh`: invocación de `gh release create` sin `--target` ni comprobación de sincronización previa con `origin/main`.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - Extraer la lógica de cálculo de notas y release a la biblioteca compartida `scripts/agent/lib/release-notes.sh`.
  - Abortar si falta el tag de la versión inmediatamente anterior en lugar de generar un log acumulado amplio.
  - Deduplicar entradas del changelog por asunto normalizado del commit.
  - Exigir comprobación de que el HEAD local está pusheado en `origin/main` y pasar `--target <SHA>` a la CLI de GitHub.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/update-changelog.sh`
- `scripts/agent/close-sprint.sh`
- `scripts/agent/promote-to-main.sh`
- `scripts/agent/lib/release-notes.sh`
- `tests/test-release-notes.sh`
- `.agents/tasks/task-293.md`

## Dependencias

- **Dependencias**: T-292

## Criterios de done

- [ ] Biblioteca `scripts/agent/lib/release-notes.sh` implementada y compartida entre scripts.
- [ ] Validación de rango falla limpiamente si el tag previo no existe localmente.
- [ ] Entradas del changelog deduplicadas con éxito.
- [ ] `gh release create` invocado con `--target <SHA>` tras validar push previo.
- [ ] Pruebas en `tests/test-release-notes.sh` con fixtures de rango, duplicados y tag.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`)
