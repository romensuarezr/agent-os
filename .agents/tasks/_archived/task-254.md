# Task-254: Heurística y Rol Evaluador de Memoria Arquitectónica (ADR & Doc Advisor)

## Objetivo
Implementar el script determinista `scripts/agent/adr-advisor.sh` y actualizar la habilidad `.agents/skills/adr-decision-recorder/SKILL.md` para evaluar al término de cada tarea o sprint si los cambios introducidos ameritan la creación o actualización de registros de decisión arquitectónica (ADR) en `docs/adrs/`.

## Contexto técnico
El proyecto cuenta con la habilidad `adr-decision-recorder` y un directorio canónico `docs/adrs/`, pero carece de un evaluador determinista proactivo que analice los digests de diseño (`docs/sprints/design-decisions/`) y los diffs para alertar sobre decisiones arquitectónicas no registradas (como incorporación de servicios soberanos en Coolify, cambios en `fleet.yaml` o nuevos contratos CLI).

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 48 / 2026-11-30
- **Diseño y arquitectura aprobados por**: Humano (Operador en Sprint Planning)
- **Decisiones e interfaces selladas**:
  - `scripts/agent/adr-advisor.sh`:
    - Script bash/python determinista a $0 tokens con opciones `--task-id <ID>`, `--sprint <ID>`, `--check` y `--json`.
    - Evalúa heurísticas objetivas de impacto arquitectónico:
      1. Modificaciones a topología de nodos o servicios (`fleet.yaml`, `fleet.example.yaml`).
      2. Nuevas herramientas CLI o scripts core (`installed_clis` o adición a tabla `AGENTS.md`).
      3. Modificación de políticas de seguridad, gobernanza o sandboxing (ej. non-root, bypasses, tokens).
    - Si detecta un disparador arquitectónico, emite una recomendación estructurada indicando título propuesto, contexto y plantilla para formalizar el ADR.
  - `.agents/skills/adr-decision-recorder/SKILL.md`:
    - Incorporar la guía de uso de `adr-advisor.sh` como disparador proactivo de la habilidad.
  - `scripts/agent/close-sprint.sh`:
    - Integrar llamada no bloqueante a `adr-advisor.sh` para incluir en el resumen final si hay decisiones pendientes de formalización como ADR.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/adr-advisor.sh`
- `.agents/skills/adr-decision-recorder/SKILL.md`
- `scripts/agent/close-sprint.sh`
- `tests/validate-control-plane.sh`
- `AGENTS.md`

## Skills
- `agent-os-scripts`
- `doc-maintainer`

## Criterios de done
- [x] `scripts/agent/adr-advisor.sh` implementado con permisos `+x`, `bash -n` y soporte `--help` y `--json`.
- [x] Detección heurística determinista basada en reglas objetivas (topología, CLI, seguridad).
- [x] Integración en `close-sprint.sh` reportando avisos informativos sobre ADRs sugeridos.
- [x] `.agents/skills/adr-decision-recorder/SKILL.md` actualizada con el nuevo flujo.
- [x] `tests/validate-control-plane.sh` permanece en verde (38/38).

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-30 13:13 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-254-adr-advisor
- [x] Lock activo: .agent-session.lock (T-254)
- [x] Sesión cerrada correctamente
