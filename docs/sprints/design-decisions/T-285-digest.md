# Executive Design Digest — T-285

## 🎯 Objetivo
Cerrar la palanca de delegación señalada al cierre del Sprint 54: la ejecución de tareas delegadas debe hacerse vía el arnés determinista `scripts/agent/opencode-dispatch.sh` con un modelo del inventario vivo (`.agents/config/model-inventory.yaml`, `tool_ok` ≤7d y fuera de denylist), nunca vía subagentes de sesión; y el modo `direct` (mono-agente en la sesión del coordinador, `<=3` archivos) solo puede activarse tras una parada explícita a humano que lo autorice para esa tarea.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `SIN_REVISOR` (Rondas: 1)
- **Síntesis de Diseño**: Revisor no disponible (timeout o conexión rehusada). Se activa fallback seguro a aprobación manual clásica.
- **Prospección Scout**: `CONFORME (sprint-55-research.md)`
  - Activos analizados**:
  - `.agents/skills/orchestrator/SKILL.md`: §6 y §6.1 contemplaban modo `direct` mono-agente en la sesión del coordinador auto-aplicable para `<=3` archivos sin confirmación humana previa.
  - `scripts/agent/opencode-dispatch.sh`: lanzador del arnés sobre worktrees con modelo explícito.
  - `.agents/config/model-inventory.yaml`: catálogo vivo de modelos gratuitos descubiertos y probados.
- **Mensaje de Cierre**: `feat(T-285): cierre de tarea T-285`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/tasks/_archived/task-285.md`
- `docs/sprints/sprint-55.md`

## 🧠 Skills Declaradas y Aplicadas
- Ninguna skill adicional registrada.
