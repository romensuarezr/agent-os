# Executive Design Digest — T-248

## 🎯 Objetivo
Homologar las nuevas versiones de upstream detectadas por la sonda determinista (`hermes` v0.23.5 e `infisical` v0.45.15), actualizar las versiones declaradas en la configuración canónica de flota y asegurar compatibilidad de contratos.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `CONSENSO` (Rondas: 1)
- **Síntesis de Diseño**: El plan de Task-248 está acotado a una caja de archivos coherente y libre de breaking changes. En .agents/config/fleet.example.yaml, infisical ya figura homologado en 0.45.15 dentro de local_environment.installed_clis, mientras que la incorporación de hermes (0.23.5) sigue el mismo esquema declarativo usado por opencode e infisical; asimismo, .agents/config/fleet.yaml está excluido por .gitignore, preservando la regla de no commitear infraestructura personal.

En scripts/agent/check-tooling-updates.sh, actualizar los fallbacks de detect_installed_version() para hermes (de 0.23.3 a 0.23.5) e infisical (de 0.45.14 a 0.45.15) e incorporar la lectura semver desde .agents/config/fleet.example.yaml para hermes replica el patrón ya existente para opencode y glances. Las validaciones previstas (bash -n, ejecución de check-tooling-updates.sh, fleet-doctor.sh, validate-control-plane.sh y locator-hygiene.sh) cubren adecuadamente la verificación determinista.
- **Prospección Scout**: `OMITIDO (sin research registrado / tarea heredada)`
- **Mensaje de Cierre**: `feat(T-248): homologacion y actualizacion de herramientas de flota hermes e infisical`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/config/fleet.example.yaml`
- `.agents/tasks/_archived/task-248.md`
- `docs/sprints/sprint-47.md`
- `scripts/agent/check-tooling-updates.sh`

## 🧠 Skills Declaradas y Aplicadas
- `tooling-advisor`
- `tool-inventory`
