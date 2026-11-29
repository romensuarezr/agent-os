# Task-250: Skill y Cliente CLI `bytebox-curator` para Gestión de Snippets y Knowledge Base

## Objetivo
Implementar el cliente CLI determinista `scripts/agent/bytebox.sh` y la correspondiente habilidad `.agents/skills/bytebox-curator/SKILL.md` para permitir a la flota interactuar con la instancia soberana de ByteBox sin consumo innecesario de tokens.

## Contexto técnico
La flota cuenta con el servicio ByteBox en topología (`nodes.<nodo-orquestacion>.services.bytebox`), pero carece de un cliente CLI agnóstico y una skill estándar para que los agentes guarden snippets de código, configuraciones y recetas operativas directamente desde scripts bash deterministas.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 47 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - `scripts/agent/bytebox.sh`: script bash determinista con soporte de subcomandos `save`, `get`, `list`, `search`, `--help` y `--json`.
  - Autenticación zero-leak: lectura opcional de variables de entorno o parámetros sin exponer tokens en stdout/stderr ni argv no protegido.
  - Creación de `.agents/skills/bytebox-curator/SKILL.md` con frontmatter estándar, casos de uso, ejemplos de comandos y reglas de higiene.
  - Registro de `bytebox.sh` en la tabla canónica de herramientas CLI en `AGENTS.md`.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/bytebox.sh` (nuevo)
- `.agents/skills/bytebox-curator/SKILL.md` (nuevo)
- `AGENTS.md`
- `.agents/config/known-web-tools.yaml`

## Skills
- `creador-habilidades`
- `agent-os-scripts`

## Criterios de done
- [ ] `scripts/agent/bytebox.sh` implementado con permisos `+x`, `bash -n` conforme y soporte `--help`.
- [ ] Subcomandos deterministas con captura segura de errores y salida JSON.
- [ ] `.agents/skills/bytebox-curator/SKILL.md` creado siguiendo el estándar oficial de habilidades.
- [ ] `AGENTS.md` actualizado en su tabla canónica.
- [ ] Cero credenciales ni URLs privadas hardcodeadas (usa variables o config de flota).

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
