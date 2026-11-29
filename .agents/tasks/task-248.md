# Task-248: Homologación y Actualización de Herramientas de Flota (Hermes `v0.23.5` e Infisical `v0.45.15`)

## Objetivo
Homologar las nuevas versiones de upstream detectadas por la sonda determinista (`hermes` v0.23.5 e `infisical` v0.45.15), actualizar las versiones declaradas en la configuración canónica de flota y asegurar compatibilidad de contratos.

## Contexto técnico
La sonda determinista `check-tooling-updates.sh` detectó actualizaciones disponibles para `hermes` (de 0.23.3 a 0.23.5 en GitHub) y para `infisical` (de 0.45.14 a 0.45.15 en npm). Es necesario verificar compatibilidad de sintaxis CLI, actualizar `.agents/config/fleet.example.yaml`, sincronizar `.agents/config/skills-manifest.yaml` y registrar la homologación en el historial.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 47 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - Verificar changelogs de Hermes v0.23.5 e Infisical v0.45.15 confirmando ausencia de breaking changes en subcomandos utilizados por Agent OS (`hermes chat`, `infisical secrets get/set/export`).
  - Actualizar `.agents/config/fleet.example.yaml` reflejando las versiones homologadas.
  - Asegurar que `scripts/agent/check-tooling-updates.sh` y sondas de `fleet-doctor.sh` no presenten regresiones.
  - Actualizar `docs/idea-inbox/_archived/` si procede y archivar registro de homologación.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `.agents/config/fleet.example.yaml`
- `.agents/config/fleet.yaml` (si existe)
- `scripts/agent/check-tooling-updates.sh`

## Skills
- `tooling-advisor`
- `tool-inventory`

## Criterios de done
- [ ] Versiones de Hermes (0.23.5) e Infisical (0.45.15) homologadas y documentadas sin incompatibilidades.
- [ ] `.agents/config/fleet.example.yaml` refleja las nuevas versiones.
- [ ] `check-tooling-updates.sh` y `fleet-doctor.sh` ejecutan limpiamente en modo $0 tokens.
- [ ] Cero credenciales ni rutas locales expuestas en configuraciones.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [ ] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO | REVISADO_CON_CAMBIOS | ESCALADO_A_HUMANO | SIN_REVISOR]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [ ] Plan presentado al usuario (Fase 3.5)
- [ ] APROBADO recibido — fecha/hora: 2026-11-29 17:34 UTC (Régimen Desatendido sellado en Planning)
- [ ] Rama creada: ___
- [ ] Lock activo: ___
- [ ] Sesión cerrada correctamente
