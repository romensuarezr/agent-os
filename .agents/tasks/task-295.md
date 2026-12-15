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

## Ampliación: contradicciones y estado (auditoría 2026-12-15)

- Norma única: cada norma vive en un archivo canónico (régimen A y
  modo direct en la skill orchestrator); el resto solo referencia.
  Test de consistencia en CI que falla si una copia reexplica la
  norma o si las referencias se rompen. Resolver la contradicción
  direct entre session-start y la skill orchestrator, y SIN_REVISOR
  dejando pasar en desatendido.
- Cada transición de estado actualiza sprint file y roadmap en el
  mismo script determinista, con el estado acreditado en el JSON.
- Heartbeat solo ante bloqueo o cambio de estado, generado desde
  registros: el bloqueo lo detecta el ledger de transiciones y el
  estado de workers, no un latido periódico redactado.
- Plantilla de tarea: cada criterio con su comando o test.
- Tabla de rendición generada desde dispatched.jsonl.

## Caja ampliada
- scripts/agent/materialize-sprint.sh
- scripts/agent/derive-lanes.py
- scripts/agent/check-inbox.sh
- tests/test-materialize-sprint.sh
- tests/test-norm-consistency.sh
- .agents/workflows/sprint-planning.md
- .agents/workflows/session-start.md
- .agents/skills/orchestrator/SKILL.md
- .agents/tasks/task-295.md

## Corrección de huecos (repaso PR #60, 2026-12-15)

check-inbox.sh ya existe: ampliarlo a --json, no crearlo. Caja
completa además: scripts/agent/check-sprint.sh, scripts/agent/scout.sh,
plantilla de tarea y generación de tabla desde dispatched.jsonl.
Criterios con test: materialize-sprint valida completitud o aborta
(fixture sin research en rojo); test de consistencia de normas en
verde; derive-lanes con fixture de dependencias y cajas.
