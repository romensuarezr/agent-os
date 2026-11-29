# Task-249: Generación Automática del Manifest de Assets en `close-sprint.sh`

## Objetivo
Implementar la regeneración declarativa y determinista del inventario de assets y skills (`skills-manifest.yaml`) integrada en el flujo de `close-sprint.sh`, eliminando el mantenimiento manual de inventario pendiente en el Backlog.

## Contexto técnico
El backlog arrastraba la necesidad de un generador determinista que escanee `.agents/skills/`, perfiles y workflows para actualizar `.agents/config/skills-manifest.yaml` automáticamente. Actualmente, el manifest requiere actualizaciones manuales que pueden divergir si se agregan skills o herramientas sin sincronizar el archivo.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 47 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - Crear `scripts/agent/generate-skills-manifest.sh` (o módulo determinista) con soporte `--check`, `--json` y `--apply`.
  - El generador escanea `.agents/skills/*/SKILL.md` extrayendo nombre, descripción de frontmatter, dependencias y rutas relativas, ordenado alfabéticamente de forma reproducible.
  - Integrar llamada en `scripts/agent/close-sprint.sh` para que se refresque automáticamente antes del commit de cierre, incorporando el archivo al staging de cierre.
  - Asegurar que `sync.sh` y `install.sh` respeten el manifest regenerado.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/generate-skills-manifest.sh` (nuevo)
- `scripts/agent/close-sprint.sh`
- `.agents/config/skills-manifest.yaml`

## Skills
- `agent-os-scripts`
- `creador-habilidades`

## Criterios de done
- [ ] `generate-skills-manifest.sh` ejecutable (+x), idempotente y determinista.
- [ ] `skills-manifest.yaml` regenerado fielmente con todas las skills activas.
- [ ] `close-sprint.sh` invoca la regeneración e incluye el archivo en staging si hubo cambios.
- [ ] Tests de control plane validan la coherencia y permisos del script.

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
