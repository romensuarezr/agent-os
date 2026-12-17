# Task-297: planificación única, arranque único y solapes

## Objetivo
Planificación triple fuera: un solo plan inyectado al worker o
ninguno, deliberación que bloquea o no se paga. Arranque único:
los mismos checks una vez entre AGENTS, onboarding,
coordinator-boot y session-start; catálogo de scripts en un sitio.
Solapes install/sync y denylist duplicada a fuente única.
Criterios con test por pieza.

## Caja de archivos
- .agents/workflows/session-start.md
- AGENTS.md
- .agents/AGENT_ONBOARDING.md
- .agents/templates/AGENT_ONBOARDING.project.md
- .agents/rules/global/coordinator-boot.md
- .agents/profiles/coordinator.md
- scripts/agent/opencode-dispatch.sh
- tests/test-arranque-unico.sh
- .agents/tasks/task-297.md

## Ampliación (2026-12-17, tras auditoría del PR #83)
Caja ampliada con AGENTS.md y perfil coordinator: arranque único
referenciado, no repetido.
