# Task-298: session-start como puerta única con evidencia

## Objetivo
Script determinista de arranque que devuelve JSON 1 línea: rol, sprint, régimen, siguiente tarea, regla de despacho. Rol declarado, coordinador no implementa. Informe y confirmación antes de trabajar. Norma única frente a regla de 3 archivos. Check de origin en check-session.sh consumido por sprint-planning.

## Caja de archivos
- scripts/agent/session-start.sh
- scripts/agent/check-session.sh
- scripts/agent/close-session.sh
- scripts/agent/promote-to-main.sh
- scripts/agent/git-gardener.sh
- scripts/agent/materialize-sprint.sh
- scripts/agent/validate-sprint-planning.sh
- scripts/agent/opencode-dispatch.sh
- scripts/agent/worktree-dispatch.sh
- .agents/workflows/session-start.md
- .agents/context/sprint-ledger.jsonl
- tests/test-session-start.sh
- tests/test-close-session.sh
- tests/test-promote-to-main.sh
- tests/test-git-gardener.sh
- tests/test-ledgers.sh
- tests/test-box-validation.sh
- tests/test-sprint-regime.sh
- tests/test-dispatch-concurrency.sh
- tests/test-close-classify.sh

## Criterios
- [ ] Script session-start.sh devuelve JSON en una línea con rol, sprint, régimen, siguiente tarea y regla de despacho — test: `bash tests/test-session-start.sh`
- [ ] Rol declarado en JSON; coordinador no implementa lógica — test: `bash tests/test-session-start.sh --role-check`
- [ ] Informe de situación y confirmación antes de trabajar — test: `bash tests/test-session-start.sh --confirm`
- [ ] Norma única frente a la regla de 3 archivos — test: `bash tests/test-session-start.sh --single-norm`
- [ ] Check de origin en check-session.sh consumido también por sprint-planning — test: `bash tests/test-session-start.sh --origin-check`
- [ ] Cierre de sesión deja el árbol limpio o clasificado — test: `bash tests/test-close-session.sh --clean-tree`
- [ ] Vuelta a main con pull tras merge sin reset duro sin declarar — test: `bash tests/test-promote-to-main.sh --no-reset`
- [ ] Propuesta de borrado de ramas mergeadas — test: `bash tests/test-git-gardener.sh --dry-run`
- [ ] Ledgers fuera del árbol — test: `bash tests/test-ledgers.sh --out-of-tree`
- [ ] Validación determinista de la caja contra el repo al materializar y al despachar: cada archivo existe o está declarado nuevo de verdad, ningún archivo marcado nuevo ya existe, cada criterio tiene su test en la caja; si algo no cuadra, se para con el hueco literal — test: `bash tests/test-box-validation.sh --repo-check`
- [ ] El régimen sellado en planning se escribe en la misma sección del sprint file que la compuerta de session-start comprueba, para no preguntar dos veces — test: `bash tests/test-sprint-regime.sh --single-section`
- [ ] Si el harness de despacho da límite de concurrencia o error, parar y escalar a humano; nunca sustituir el despacho por subagente nativo de sesión sin worktree ni juez — test: `bash tests/test-dispatch-concurrency.sh --no-fallback`
- [ ] El cierre de sesión clasifica la implementación dejada en el árbol por un agente parado y propone borrarla; no queda para el siguiente — test: `bash tests/test-close-classify.sh --propose-delete`

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 56 / 2026-12-18
- **Aprobado por**: Humano (Operador) — régimen Tarea a tarea (Clásico)
- **Decisiones e interfaces selladas**: session-start.sh emite JSON de una línea (rol, sprint, régimen, siguiente tarea, regla de despacho); rol declarado, el coordinador no implementa; informe y confirmación antes de trabajar; norma única sustituye a la regla de 3 archivos; check de origin en check-session.sh consumido también por sprint-planning.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Dependencias
—

## Huecos observados (criterios de aceptación)
- Cierre de sesión con árbol limpio o clasificado → test `bash tests/test-close-session.sh --clean-tree`.
- Vuelta a main con pull tras merge sin reset duro sin declarar → test `bash tests/test-promote-to-main.sh --no-reset`.
- Propuesta de borrado de ramas mergeadas → test `bash tests/test-git-gardener.sh --dry-run`.
- Ledgers fuera del árbol → test `bash tests/test-ledgers.sh --out-of-tree`.
