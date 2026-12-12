# Executive Design Digest — T-273

## 🎯 Objetivo
Implementar capa «declared» del orquestador inference-matrix que lea los modelos declarados en `~/.config/opencode/opencode.jsonc` (solo nombres e IDs, nunca claves), probe de texto y `--tools echo(valor=<redacted:valor> x3 secuencial con pausa entre modelos, clasificación ok/cooldown/429/error/no-tool-call y salida JSON + tabla Markdown.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `SIN_REVISOR` (Rondas: 1)
- **Síntesis de Diseño**: Revisor no disponible (timeout o conexión rehusada). Se activa fallback seguro a aprobación manual clásica.
- **Prospección Scout**: `OMITIDO (sin research registrado / tarea heredada)`
- **Mensaje de Cierre**: `feat(ops): T-273 capa declared inference-matrix`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/skills/inferencia-gratuita/SKILL.md`
- `.agents/tasks/_archived/task-273.md`
- `docs/idea-inbox/2026-12-12-inference-matrix-declared.md`
- `docs/sprints/sprint-52.md`
- `scripts/ops/inference-matrix-declared.sh`
- `tests/ops/inference-matrix-declared.sh`

## 🧠 Skills Declaradas y Aplicadas
- Ninguna skill adicional registrada.
