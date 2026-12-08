# Sprint 50 — Guardarraíles Deterministas, Plantilla de Sprint y Reporte Final

## Estado
🟡 En curso

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| T-259 | Plantilla canónica de sprint (`.agents/templates/SPRINT_TEMPLATE.md`) y validador de formato en `check-sprint.sh` / `close-task.sh` / `close-sprint.sh` | S | ⬜ Pendiente | — | `.agents/tasks/task-259.md` |
| T-260 | Cierre automático de estado y ahorro de tokens en `close-task.sh` + `close-sprint.sh` | M | ⬜ Pendiente | T-259 | `.agents/tasks/task-260.md` |
| T-261 | Guardarraíles de flujo y reporte obligatorio al cierre (`check-session.sh`, `agent-permissions.md`, `session-start.md`, `session-close.md`) | S | ⬜ Pendiente | T-259, T-260 | `.agents/tasks/task-261.md` |
| T-262 | Validación (`validate-control-plane.sh`), archivado de Sprint 49/50 y despliegue + saneamiento en `romensuarez-web` | S | ⬜ Pendiente | T-259, T-260, T-261 | `.agents/tasks/task-262.md` |

## Régimen Operativo del Sprint
- **Régimen**: Desatendida
- **Orden de Carriles (DAG de dependencias)**:
  - Carril 1: `T-259 → T-260 → T-261 → T-262`
- **Sellado en**: 2026-12-08 (Sprint Planning Sprint 50)
