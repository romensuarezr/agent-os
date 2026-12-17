# Task-296: CI sin duplicidad y salidas con consumidor

## Objetivo
Dedup de CI (hygiene/control-plane/suites solapados, cancel-in-
progress, filtro de paths, no repetir en push a main lo acreditado
en el PR), salidas sin consumidor fuera o con lector, contexto del
worker sin skill del coordinador y con perfil coder, estados en un
solo sitio. Criterios con test por pieza.

## Caja de archivos
- .github/workflows/ci.yml
- .github/workflows/agent-os-hygiene.yml
- scripts/agent/opencode-dispatch.sh
- scripts/agent/sprint-step.sh
- scripts/agent/check-sprint.sh
- tests/test-materialize-sprint.sh
- tests/test-ci-dedup.sh
- .agents/tasks/task-296.md

## Ampliación (2026-12-17, tras auditoría del PR #82)
Caja ampliada con sprint-step.sh (model-auto --quiet), check-sprint.sh
(estados en un solo sitio: el sprint file es la única fuente) y la
suite de materialize que afirmaba la nota en roadmap.
