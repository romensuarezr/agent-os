# Task-285: Delegación vía arnés con modelo del inventario; modo directo solo tras parada a humano

## Objetivo

Cerrar la palanca de delegación señalada al cierre del Sprint 54: la ejecución
de tareas delegadas debe hacerse vía el arnés determinista
`scripts/agent/opencode-dispatch.sh` con un modelo del inventario vivo
(`.agents/config/model-inventory.yaml`, `tool_ok` ≤7d y fuera de denylist),
nunca vía subagentes de sesión; y el modo `direct` (mono-agente en la sesión
del coordinador, `<=3` archivos) solo puede activarse tras una parada
explícita a humano que lo autorice para esa tarea.

## Contexto técnico

- `scripts/agent/opencode-dispatch.sh` (T-275): lanza `opencode run -m <id>` en
  worktree, allowlist dinámica desde el inventario, timeout, captura literal,
  juez `verify-goal.sh`, bucle FAIL→reenvío (máx. 3, luego `/gate`).
- `.agents/skills/orchestrator/SKILL.md` § de enrutamiento: umbral `<=3`
  `direct` auto-aplicable sin parada a humano (a endurecer aquí).
- Playbooks: `.agents/config/orchestration-playbooks.yaml` (T-276).

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - Toda delegación pasa por `opencode-dispatch.sh` con modelo del inventario
    (`tool_ok` ≤7d ∧ fuera de denylist); prohibido el subagente de sesión como
    vía de ejecución de tareas de sprint.
  - `direct` deja de ser auto-aplicable por umbral de archivos: exige parada a
    humano con autorización explícita registrada en el informe de la tarea.
  - Sin modelo `tool_ok` disponible → fail-closed: parada y escalado, jamás
    fallback silencioso a subagente ni a `direct`.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `.agents/skills/orchestrator/SKILL.md`
- `.agents/tasks/task-285.md`
- Ampliación sellada 2026-12-15 por decisión gate del operador (la regla de la casa exige test determinista que afirme el comportamiento cambiado para skills y delegación). Una ruta por línea:
  - `tests/test-orchestration-delegation.sh`

## Dependencias

- **Dependencias**: — (primera tarea del Carril 1)

## Criterios de done

- [ ] `SKILL.md` declara la vía arnés+inventario como única de delegación y el subagente de sesión fuera de ella.
- [ ] `direct` documentado solo tras parada a humano con autorización registrada.
- [ ] Sin modelo `tool_ok`: procedimiento fail-closed declarado (sin fallback).
- [ ] Validación de consistencia de playbooks pasa sin errores.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`) — la ejecuta el coordinador en el despacho
