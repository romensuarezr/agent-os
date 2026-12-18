# Task-301: Deliberación en planning (formalización)

## Objetivo
Formaliza sección ## Diseño macro aprobado en planning + veredicto [APROBADO_EN_PLANNING] en task file. Cierra deliberación bloqueante. Consume JSON de session-start (T-298) para pre-poblar rol/sprint/régimen.

## Caja de archivos
- scripts/agent/deliberate-plan.sh
- .agents/workflows/sprint-planning.md
- .agents/templates/TASK_TEMPLATE.md
- tests/test-deliberation.sh

## Criterios
- [ ] Sección ## Diseño macro aprobado en planning en task file — test: `bash tests/test-deliberation.sh`
- [ ] Veredicto [APROBADO_EN_PLANNING] en task file — test: `bash tests/test-deliberation.sh --veredicto`
- [ ] El flujo de sprint-planning abre su propio PR en borrador con la materialización y lo presenta en la ventana de decisión con enlace y CI literal, para que el operador solo tenga que mergearlo — test: `bash tests/test-deliberation.sh --pr-auto`

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 56 / 2026-12-18
- **Aprobado por**: Humano (Operador) — régimen Tarea a tarea (Clásico)
- **Decisiones e interfaces selladas**: sección ## Diseño macro aprobado en planning + veredicto [APROBADO_EN_PLANNING] en TASK_TEMPLATE.md y deliberate-plan.sh; cierra la deliberación bloqueante; consume el JSON de session-start (T-298) para pre-poblar rol/sprint/régimen; dependencia real (caja solapada + consumidor funcional); incluye criterio de automatización del PR en borrador con enlace y CI literal.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Dependencias
T-298
