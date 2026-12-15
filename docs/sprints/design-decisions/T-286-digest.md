# Executive Design Digest — T-286

## 🎯 Objetivo
Eliminar bypasses y discrepancias de ruta hacia `main` en `worktree-merge.sh` y `promote-to-main.sh`. Vincular `merge-conditional.sh` estrictamente por SHA (`headRefOid == HEAD`), base `main`, PR abierto y verificación nominal de checks requeridos en verde. Corregir `--dry-run` para que nunca fusione de verdad y hacer que la ausencia de juez o checks evalúe a `FAIL`.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `SIN_REVISOR` (Rondas: 1)
- **Síntesis de Diseño**: Revisor no disponible (timeout o conexión rehusada). Se activa fallback seguro a aprobación manual clásica.
- **Prospección Scout**: `CONFORME (sprint-55-research.md)`
  - Activos analizados**:
  - `scripts/agent/worktree-merge.sh:129-130, 331-374`: solo invocaba `verify-goal.sh`; bandera `--skip-verify` sin log; banderas `--dry-run` y `--pr` parseadas pero inertes en la ejecución (un `--dry-run` realizaba merge real).
  - `scripts/agent/promote-to-main.sh:326, 339, 355`: bypass por perfil `staging-gate` sin gate real si la rama no es staging; llamada a `merge-conditional.sh` sin `--pr`.
  - `scripts/agent/merge-conditional.sh:41-52`: verificación de CI sin comprobación de que `headRefOid == HEAD` local, ni validación nominal de checks requeridos.
- **Mensaje de Cierre**: `feat(T-286): cierre de tarea T-286`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/tasks/_archived/task-286.md`
- `.agents/tasks/task-294.md`
- `docs/sprints/sprint-55.md`
- `scripts/ops/model-benchmark.py`
- `tests/ops/test_model_benchmark.py`

## 🧠 Skills Declaradas y Aplicadas
- Ninguna skill adicional registrada.
