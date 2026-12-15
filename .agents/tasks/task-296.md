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
- tests/test-ci-dedup.sh
- .agents/tasks/task-296.md
