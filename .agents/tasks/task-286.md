# Task-286: Una sola ruta a main: worktree-merge y promote con merge-conditional ligado a SHA

## Objetivo

Eliminar bypasses y discrepancias de ruta hacia `main` en `worktree-merge.sh` y
`promote-to-main.sh`. Vincular `merge-conditional.sh` estrictamente por SHA
(`headRefOid == HEAD`), base `main`, PR abierto y verificación nominal de checks
requeridos en verde. Corregir `--dry-run` para que nunca fusione de verdad y
hacer que la ausencia de juez o checks evalúe a `FAIL`.

## Contexto técnico

- Puntos ciegos C1, C2 y C6 del Issue #52.
- `worktree-merge.sh`: `--dry-run` y `--pr` parseados pero no usados (fusión real en dry-run).
- `promote-to-main.sh`: bypass en `--profile staging-gate` sin gate real; invocación a `merge-conditional.sh` sin `--pr`.
- `merge-conditional.sh`: condición CI no comprueba nombres de checks ni `headRefOid`.
- `scripts/agent/lib/integration-profile.py`: asigna `requires_decision_gate=false` fuera de staging.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - `worktree-merge.sh` y `promote-to-main.sh` convergen en la misma compuerta `merge-conditional.sh` con flag `--pr` obligatorio y comprobación SHA.
  - `--dry-run` en `worktree-merge.sh` es puramente simulado; no ejecuta `git merge`.
  - Si no hay juez ejecutable o checks requeridos en verde: fail-closed (`FAIL`).
  - `merge-conditional.sh` valida: PR abierto, target `main`, `headRefOid == HEAD`, y checks nominales mínimos (`Suites`, `validate-control-plane`).
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/merge-conditional.sh`
- `scripts/agent/worktree-merge.sh`
- `scripts/agent/promote-to-main.sh`
- `scripts/agent/lib/integration-profile.py`
- `tests/test-merge-conditional.sh`
- `.agents/tasks/task-286.md`

## Dependencias

- **Dependencias**: T-285

## Criterios de done

- [ ] `worktree-merge.sh` respeta `--dry-run` sin mutar ramas ni invocar `git merge`.
- [ ] `worktree-merge.sh` aplica `merge-conditional.sh` para targets a `main`.
- [ ] `promote-to-main.sh` pasa `--pr` a `merge-conditional.sh` y elimina exenciones ciegas.
- [ ] `merge-conditional.sh` comprueba SHA idéntico entre HEAD local y headRefOid del PR.
- [ ] Checks nominales requeridos son validados por nombre exacto.
- [ ] Tests en `tests/test-merge-conditional.sh` cubren fixtures rojo→verde.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`)
