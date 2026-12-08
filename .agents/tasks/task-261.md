# Task T-261: Guardarraíles de flujo y reporte obligatorio al cierre

- **Estado**: PENDIENTE
- **Aprobación**: [APROBADO_EN_PLANNING]
- **Tamaño**: S
- **Dependencias**: T-259, T-260
- **Caja de archivos**: `scripts/agent/check-session.sh`, `.agents/rules/global/agent-permissions.md`, `.agents/workflows/session-start.md`, `.agents/workflows/session-close.md`, `.agents/workflows/sprint-planning.md`

## Objetivo
Añadir detección determinista en `check-session.sh` de sprints completados sin archivar, prohibir en `agent-permissions.md` el commit manual de cierre de tarea cuando exista `close-task.sh`, y exigir en `session-start.md` / `session-close.md` la inclusión del resumen de `orchestration-report.sh` al cerrar un sprint desatendido.
