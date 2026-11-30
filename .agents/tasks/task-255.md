# Task-255: Homologación de Stack y Sonda de Flota (OpenCode `v2.4.3` y Orca `v1.4.283`)

## Objetivo
Actualizar la configuración de flota declarativa y la sonda determinista de herramientas en el core para homologar las nuevas versiones upstream detectadas: OpenCode `v2.4.3` y Orca `v1.4.283`.

## Contexto técnico
La sonda determinista `scripts/agent/check-tooling-updates.sh --generate-inbox` detectó que OpenCode avanzó de `v2.4.2` a `v2.4.3` en npm, y Orca avanzó de `v1.4.282` a `v1.4.283` en GitHub Releases. Se requiere reflejar estas versiones homologadas en la plantilla de flota y archivar las propuestas correspondientes.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 48 / 2026-11-30
- **Diseño y arquitectura aprobados por**: Humano (Operador en Sprint Planning)
- **Decisiones e interfaces selladas**:
  - Actualizar `.agents/config/fleet.example.yaml` con `opencode: "2.4.3"` y `orca: "1.4.283"`.
  - Actualizar los fallbacks de `scripts/agent/check-tooling-updates.sh` para `opencode` y `orca`.
  - Mover `docs/idea-inbox/2026-11-30-opencode-v2.4.3.md` y `docs/idea-inbox/2026-11-30-orca-v1.4.283.md` a `docs/idea-inbox/_archived/`.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `.agents/config/fleet.example.yaml`
- `scripts/agent/check-tooling-updates.sh`
- `docs/idea-inbox/_archived/2026-11-30-opencode-v2.4.3.md`
- `docs/idea-inbox/_archived/2026-11-30-orca-v1.4.283.md`

## Skills
- `agent-os-scripts`
- `tooling-advisor`

## Criterios de done
- [ ] `fleet.example.yaml` actualizado con OpenCode `2.4.3` y Orca `1.4.283`.
- [ ] `check-tooling-updates.sh` con fallbacks actualizados y ejecución limpia sin falsos positivos.
- [ ] Propuestas archivadas correctamente en `docs/idea-inbox/_archived/`.
- [ ] `tests/validate-control-plane.sh` permanece en verde (38/38).

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [ ] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO | REVISADO_CON_CAMBIOS | ESCALADO_A_HUMANO | SIN_REVISOR]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [ ] Plan presentado al usuario (Fase 3.5)
- [ ] APROBADO recibido — fecha/hora: [PENDIENTE]
- [ ] Rama creada: ___
- [ ] Lock activo: ___
- [ ] Sesión cerrada correctamente
