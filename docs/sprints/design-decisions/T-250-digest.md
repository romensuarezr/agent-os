# Executive Design Digest — T-250

## 🎯 Objetivo
Implementar el cliente CLI determinista `scripts/agent/bytebox.sh` y la correspondiente habilidad `.agents/skills/bytebox-curator/SKILL.md` para permitir a la flota interactuar con la instancia soberana de ByteBox sin consumo innecesario de tokens.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `CONSENSO` (Rondas: 1)
- **Síntesis de Diseño**: El plan técnico para T-250 es fiel al diseño macro aprobado en .agents/tasks/task-250.md y respeta estrictamente la caja de archivos autorizada (scripts/agent/bytebox.sh, .agents/skills/bytebox-curator/SKILL.md, AGENTS.md y .agents/config/known-web-tools.yaml). La arquitectura propuesta cumple con los principios de Agent OS: CLI determinista a $0 tokens con set -euo pipefail, ayuda estandarizada mediante scripts/agent/lib/cli-help.sh, soporte --json y resolución de endpoint desde fleet.yaml sin literales de infraestructura ni exposición de credenciales.

Durante la implementación deberá cuidarse que el parser de fleet.yaml contemple la ruta topológica nodes.<nodo>.services.bytebox.url además de services.bytebox.url, que la autenticación Bearer mediante BYTEBOX_API_KEY o --token evite fugas en logs/stdout/stderr, y que se valide el conjunto con bash -n, scripts/agent/lib/locator-hygiene.sh, generate-skills-manifest.sh --apply y tests/validate-control-plane.sh.
- **Prospección Scout**: `OMITIDO (sin research registrado / tarea heredada)`
- **Mensaje de Cierre**: `feat(T-250): cliente cli bytebox.sh y skill bytebox-curator`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/config/known-web-tools.yaml`
- `.agents/config/skills-manifest.yaml`
- `.agents/skills/bytebox-curator/SKILL.md`
- `.agents/tasks/_archived/task-250.md`
- `AGENTS.md`
- `docs/sprints/sprint-47.md`
- `scripts/agent/bytebox.sh`

## 🧠 Skills Declaradas y Aplicadas
- `creador-habilidades`
- `agent-os-scripts`
