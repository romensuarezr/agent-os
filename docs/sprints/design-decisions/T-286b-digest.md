# Executive Design Digest — T-286b

## 🎯 Objetivo
El parser de `scripts/agent/merge-conditional.sh` ya acepta tanto `status` (forma real de `gh pr view --json statusCheckRollup` con CheckRun) como `state` (forma legacy del stub). El riesgo abierto es de regresión: el fixture de `tests/test-merge-conditional.sh` solo emite `"state"`, así que una simplificación futura a `.get("state")` volvería a romper CI en silencio. Este fix acotado añade cobertura del JSON real de CheckRun y bloquea la regresión.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `SIN_REVISOR` (Rondas: 1)
- **Síntesis de Diseño**: Revisor no disponible (timeout o conexión rehusada). Se activa fallback seguro a aprobación manual clásica.
- **Prospección Scout**: `OMITIDO (sin research registrado / tarea heredada)`
- **Mensaje de Cierre**: `--task-id (T-286b)`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/tasks/_archived/task-286b.md`
- `docs/sprints/sprint-55.md`

## 🧠 Skills Declaradas y Aplicadas
- Ninguna skill adicional registrada.
