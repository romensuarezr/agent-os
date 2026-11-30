# Executive Design Digest — T-249

## 🎯 Objetivo
Implementar la regeneración declarativa y determinista del inventario de assets y skills (`skills-manifest.yaml`) integrada en el flujo de `close-sprint.sh`, eliminando el mantenimiento manual de inventario pendiente en el Backlog.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `CONSENSO` (Rondas: 1)
- **Síntesis de Diseño**: El plan de implementación para T-249 cumple íntegramente con el diseño macro aprobado en .agents/tasks/task-249.md y respeta estrictamente la caja de archivos autorizados (scripts/agent/generate-skills-manifest.sh, scripts/agent/close-sprint.sh y .agents/config/skills-manifest.yaml). La separación en un script dedicado con soporte para --check, --apply, --json y --help mantiene el principio SRP, garantiza ejecución determinista a coste $0 y preserva metadatos existentes (scope, stacks, infra, optional) en .agents/config/skills-manifest.yaml para las 34 skills actuales.

La integración propuesta en scripts/agent/close-sprint.sh antes del commit atómico y de la verificación de scripts/agent/lib/locator-hygiene.sh asegura que cualquier actualización del manifiesto quede auditada y staged en el cierre de sprint sin intervención manual ni regresiones de portabilidad.
- **Prospección Scout**: `OMITIDO (sin research registrado / tarea heredada)`
- **Mensaje de Cierre**: `feat(T-249): generacion automatica de skills-manifest en close-sprint`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/config/skills-manifest.yaml`
- `.agents/tasks/_archived/task-249.md`
- `docs/sprints/sprint-47.md`
- `scripts/agent/close-sprint.sh`
- `scripts/agent/generate-skills-manifest.sh`

## 🧠 Skills Declaradas y Aplicadas
- `agent-os-scripts`
- `creador-habilidades`
