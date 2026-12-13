# Task T-276 — Regla dura de no-edición del coordinador e informe de enrutamiento

## Estado
⬜ Pendiente

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 53 / 2026-12-13
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Añadir sección explícita en `.agents/skills/orchestrator/SKILL.md`:
    - **Regla dura de no-edición del coordinador**: en flujos `plan-big-execute-small` delegados a OpenCode, Antigravity (coordinador) **no edita código de tarea**; solo planifica, redacta instrucciones/contratos, revisa diffs y ejecuta compuertas (`/judge`, `/gate`, `/merge`).
    - Mantener umbral `<= 3` archivos (`direct`), circuit breaker de 3 `FAIL` → `/gate` y Decision Gate antes de `/promote`.
    - Plantilla literal obligatoria de **Informe de Enrutamiento por tarea**: `task_id`, `modelo/combo`, `intentos`, `latencia_s`, `veredicto_juez`, `modelo_servido`, `cuota_preservada`, y referencia a logs literales (prohibido usar placeholders).
  - Reflejar la restricción en `.agents/config/orchestration-playbooks.yaml` (`plan-big-execute-small.roles` / `coordinator_may_edit_task_code: false`).
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
- `.agents/skills/orchestrator/SKILL.md`
- `.agents/config/orchestration-playbooks.yaml`

## Criterios de aceptación
1. Regla dura explícita en `SKILL.md` y reflejada en `orchestration-playbooks.yaml`.
2. Plantilla de informe de enrutamiento incluye todos los campos exigidos y prohíbe placeholders.
3. No altera ni contradice la regla de umbral `<= 3`, circuit breaker ni Decision Gate.
