# Task-292: Sincronización honesta: sync.sh con exit parcial honesto y ledger bloqueante

## Objetivo

Evitar que `sync.sh` reporte éxito total y avance la marca de versión
(`last-sync.md`) cuando existan omisiones o errores parciales. Asegurar respaldos
preventivos ante sobrescrituras de archivos críticos como `model-denylist.yaml` y
rechazar flags contradictorios.

## Contexto técnico

- Puntos ciegos C4, C5 y C6 (CI/sync/seguridad) del Issue #52.
- `sync.sh`: avanza `last-sync.md` y devuelve exit 0 a pesar de fallos en la copia; elimina sin backup previo; sobreescribe configuraciones locales protegidas.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - `sync.sh` devuelve un código de salida específico ante fallos parciales (exit != 0) e inventaría los activos pendientes.
  - `last-sync.md` no avanza su cabecera si la sincronización no fue completada al 100%.
  - Se genera backup de seguridad de configuraciones locales antes de cualquier sobreescritura.
  - Flags incompatibles provocan aborto inmediato.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/sync.sh`
- `tests/test-sync.sh`
- `.agents/tasks/task-292.md`

## Dependencias

- **Dependencias**: T-291

## Criterios de done

- [ ] `sync.sh` retorna código no nulo cuando hay errores u omisiones en activos.
- [ ] `last-sync.md` no se actualiza falsamente ante sincronizaciones parciales.
- [ ] Copia de respaldo automática de archivos sensibles antes de reemplazarlos.
- [ ] Pruebas en `tests/test-sync.sh` validan la salida parcial honesta.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`)
