# Task-288: Juez desacoplado desde la base protegida y strict real

## Objetivo

Garantizar que el evaluador (`verify-goal.sh`, `security-scan.sh`) no pueda ser
modificado ni eludido por la propia rama bajo revisión en `merge-conditional.sh`.
Hacer operativo el flag `--strict` en `verify-goal.sh` para rechazar omisiones,
diffs vacíos y ausencia de escáner de seguridad.

## Contexto técnico

- Puntos ciegos C4 y C5 del Issue #52.
- `verify-goal.sh`: flag `--strict` inerte; omisiones permitidas (`--skip-tests`, etc.); diff vacío evalúa a `PASS`; escáner ausente pone `SECURITY_PASS=true`.
- `merge-conditional.sh`: ejecuta las compuertas desde el árbol juzgado, permitiendo que un diff altere su propia evaluación.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - `merge-conditional.sh` invoca scripts de compuerta (`verify-goal.sh`, etc.) extraídos de la base protegida (`origin/main`), no del árbol bajo revisión.
  - Comprobación estricta de exit code 0 y JSON coherente de los verificadores.
  - `verify-goal.sh --strict`: diff vacío = `FAIL`; omisión de pruebas o escáner = `FAIL`; herramientas ausentes = `FAIL`.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/verify-goal.sh`
- `scripts/agent/merge-conditional.sh`
- `tests/test-verify-goal.sh`
- `.agents/tasks/task-288.md`

## Dependencias

- **Dependencias**: T-287

## Criterios de done

- [ ] `merge-conditional.sh` ejecuta herramientas de validación de la base canónica.
- [ ] `verify-goal.sh --strict` falla si el diff está vacío o no hay archivos modificados.
- [ ] `verify-goal.sh --strict` falla si el escáner de seguridad está ausente o falla.
- [ ] Omisiones (`--skip-*`) prohibidas en modo strict.
- [ ] Tests en `tests/test-verify-goal.sh` validan todos los casos límite.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`)
