# Task T-260: Cierre automático de estado y ahorro de tokens en close-task.sh + close-sprint.sh

- **Estado**: PENDIENTE
- **Aprobación**: [APROBADO_EN_PLANNING]
- **Tamaño**: M
- **Dependencias**: T-259
- **Caja de archivos**: `scripts/agent/close-task.sh`, `scripts/agent/close-sprint.sh`

## Objetivo
Hacer que `close-task.sh` marque automáticamente `✅ Hecho` en la columna `Estado` del `sprint-XX.md` y `- [x] Sesión cerrada correctamente` en `task-XXX.md` (sin edición manual del LLM), y que al quedar todas las tareas del sprint completadas invoque automáticamente `close-sprint.sh` + `orchestration-report.sh`.
