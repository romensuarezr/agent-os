# Executive Design Digest — T-297

## 🎯 Objetivo
Planificación triple fuera: un solo plan inyectado al worker o ninguno, deliberación que bloquea o no se paga. Arranque único: los mismos checks una vez entre AGENTS, onboarding, coordinator-boot y session-start; catálogo de scripts en un sitio. Solapes install/sync y denylist duplicada a fuente única. Criterios con test por pieza.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `SIN_REVISOR` (Rondas: 1)
- **Síntesis de Diseño**: Revisor no disponible (timeout o conexión rehusada). Se activa fallback seguro a aprobación manual clásica.
- **Prospección Scout**: `OMITIDO (sin research registrado / tarea heredada)`
- **Mensaje de Cierre**: `feat(T-297): cierre de tarea T-297 [override: deliberación SIN_REVISOR; entrega hecha con el operador y mergeada por él en PR #83 con CI 5/5]`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/tasks/_archived/task-297.md`
- `docs/sprints/sprint-55.md`

## 🧠 Skills Declaradas y Aplicadas
- Ninguna skill adicional registrada.
