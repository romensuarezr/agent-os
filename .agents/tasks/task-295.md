# Task-295: planning y arranque deterministas

## Objetivo
Que sprint-planning y session-start dejen de ejecutarse a mano:
materialize-sprint.sh desde propuesta aprobada en JSON con
validación de completitud, derive-lanes.py, check-inbox.sh --json,
extractos por script en vez de lecturas completas, ventanas de
decisión por plantilla generada, plan-draft desde el task file,
check-sprint --next --json, spillover desde checkboxes y esqueleto
de research por scout.sh. Telemetría en el ledger y prueba e2e en
repo desechable antes de uso real.

## Caja de archivos
- scripts/agent/materialize-sprint.sh
- scripts/agent/derive-lanes.py
- scripts/agent/check-inbox.sh
- tests/test-materialize-sprint.sh
- .agents/workflows/sprint-planning.md
- .agents/tasks/task-295.md
