# Task-294: sprint-step.sh — transiciones de estado deterministas

## Objetivo
Agrupar la fontanería del coordinador en un script por transición:
`scripts/agent/sprint-step.sh` con subcomandos `amplify-box`,
`dispatch`, `evaluate` y `close`, que ejecute en local la secuencia
completa de git, gh, juez y registro y devuelva un JSON corto con
el veredicto. El coordinador decide la transición y lee el
resultado; no ejecuta decenas de comandos ni interpreta salidas
largas.

## Caja de archivos
- scripts/agent/sprint-step.sh
- tests/test-sprint-step.sh
- .agents/skills/orchestrator/SKILL.md
- .agents/tasks/task-294.md

## Criterios
- Cada subcomando es fail-closed: ante cualquier paso fallido,
  JSON con error y exit != 0, sin estado parcial silencioso.
- Salida JSON corta y estable por transición, con marcas de
  evidencia.
- Test determinista rojo→verde por subcomando con fixtures.
- La skill orchestrator indica usar sprint-step.sh para las
  transiciones cubiertas en vez de comandos sueltos.
