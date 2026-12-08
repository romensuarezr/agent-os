# Task T-259: Plantilla canónica de sprint y validador determinista de formato

- **Estado**: PENDIENTE
- **Aprobación**: [APROBADO_EN_PLANNING]
- **Tamaño**: S
- **Dependencias**: —
- **Caja de archivos**: `.agents/templates/SPRINT_TEMPLATE.md`, `scripts/agent/close-task.sh`, `scripts/agent/close-sprint.sh`, `scripts/agent/check-sprint.sh`, `scripts/agent/assets-manifest.txt`

## Objetivo
Crear `.agents/templates/SPRINT_TEMPLATE.md` con la columna `Estado` y formato estándar (`| T-XXX |`), actualizar `close-task.sh` y `close-sprint.sh` para tolerar `| **T-XXX** |` en sprints históricos, y añadir validación de formato en `check-sprint.sh`.
