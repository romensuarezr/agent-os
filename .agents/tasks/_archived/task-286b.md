# Task-286b: Fixture de merge-conditional con `status` real de CheckRun (regresión)

## Objetivo

El parser de `scripts/agent/merge-conditional.sh` ya acepta tanto `status`
(forma real de `gh pr view --json statusCheckRollup` con CheckRun) como
`state` (forma legacy del stub). El riesgo abierto es de regresión: el fixture
de `tests/test-merge-conditional.sh` solo emite `"state"`, así que una
simplificación futura a `.get("state")` volvería a romper CI en silencio.
Este fix acotado añade cobertura del JSON real de CheckRun y bloquea la
regresión.

## Contexto técnico

- PR #62 (T-286) mergeado (`c79ad90`): línea
  `state = r.get("status") or r.get("state") or ""` ya en `main`.
- `gh pr view 62 --json statusCheckRollup` emite por check:
  `{"__typename":"CheckRun","status":"COMPLETED","conclusion":"SUCCESS",...}`
  — sin clave `state`.
- El stub actual de `tests/test-merge-conditional.sh` emite `"state"`.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (coordinador, 2026-12-15, continuación tras parada de Antigravity)
- **Decisiones e interfaces selladas**:
  - Sin cambio de comportamiento en `merge-conditional.sh` salvo que el test lo exija.
  - El stub pasa a emitir la forma real de CheckRun (`"__typename":"CheckRun","status":...`)
    manteniendo un caso con `"state"` legacy para la compatibilidad declarada.
  - Rojo→verde: con `status` real, la condición CI debe dar PASS; con conclusión
    FAILURE debe dar FAIL nombrando los checks.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `tests/test-merge-conditional.sh`
- `scripts/agent/merge-conditional.sh`

## Dependencias

- **Dependencias**: T-286

## Criterios de done

- [ ] El stub emite CheckRun real (`status`/`conclusion`) y el caso SUCCESS pasa.
- [ ] Caso FAILURE con `status` sigue fallando nombrando la condición CI.
- [ ] `bash tests/test-merge-conditional.sh` verde y `validate-control-plane.sh` sin regresión.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING — Sprint 55, 2026-12-15
- [ ] Deliberación técnica (`deliberate-plan.sh`) — la ejecuta el coordinador en el despacho
