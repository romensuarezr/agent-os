# Executive Design Digest — T-289

## 🎯 Objetivo
Establecer un registro obligatorio y verificable para cualquier excepción o bypass (`--force-adhoc`, `--skip-verify`, etc.) a través de un ledger dedicado. Asegurar que `worktree-dispatch.sh` requiera sprint activo, acote `rm -rf` a rutas válidas y verifique ancestros en `origin/main`. Endurecer `opencode-dispatch.sh` contra denylist y estados corruptos de worktrees.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `SIN_REVISOR` (Rondas: 1)
- **Síntesis de Diseño**: Revisor no disponible (timeout o conexión rehusada). Se activa fallback seguro a aprobación manual clásica.
- **Prospección Scout**: `CONFORME (sprint-55-research.md)`
  - Activos analizados**:
  - `scripts/agent/worktree-dispatch.sh:130-152, 295, 375-379`: omisión de sprint no daba error (plan-gate no corría); `--force-adhoc` sin registro en ledger; `rm -rf` indiscriminado sobre cualquier ruta con `--force --path`.
  - `scripts/agent/opencode-dispatch.sh:445-468, 708`: registros JSONL no auditados contra `git worktree list`; `AGENT_OS_TEST_MODE=<redacted:AGENT_OS_TEST_MODE> desactivaba gates sin log.
  - Punto ciego resuelto (C7, C8, C9)**:
- **Mensaje de Cierre**: `feat(T-289): cierre de tarea T-289 [override: deliberación SIN_REVISOR; aprobación del operador registrada; entrega verificada en PR #73 con CI 5/5]`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/tasks/_archived/task-289.md`
- `docs/sprints/sprint-55.md`

## 🧠 Skills Declaradas y Aplicadas
- Ninguna skill adicional registrada.
