# Task T-278 — Cierre E2E real delegado y PR en borrador

## Estado
⬜ Pendiente

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 53 / 2026-12-13
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Delegar una tarea real completa a OpenCode usando el defecto ganador de T-277 a través de `scripts/agent/opencode-dispatch.sh`.
  - Antigravity revisa el diff sin editar código de tarea y valida `verify-goal.sh --fast` + `tests/validate-control-plane.sh`.
  - Emitir informe de enrutamiento literal (modelo/combo, intentos, veredicto, cuota preservada, salidas literales).
  - Abrir PR en borrador (`gh pr create --draft`) con todo el Sprint 53 incluido `.agents/config/model-inventory.yaml`. **Prohibido mergear** nada sin OK explícito del operador.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
- `docs/sprints/sprint-53.md`
- `docs/sprints/sprint-53-e2e-benchmark.md`

## Criterios de aceptación
1. Tarea real completa ejecutada por OpenCode y revisada por Antigravity sin ediciones de código de tarea por el coordinador.
2. Informe de enrutamiento literal completo y sin placeholders.
3. PR en borrador abierto, cero secretos en Git y cero merges realizados.
