# Task-251: Endurecimiento y Verificación de Promoción a `main` (`promote-to-main.sh`) y Publicación Remota

## Objetivo
Certificar el flujo seguro de promoción y publicación controlada desde `multi-agent` hacia `main` usando `scripts/agent/promote-to-main.sh`, garantizando la sincronización de etiquetas, pre-flight de working tree limpio, verificación de suite de control plane y convergencia final del Sprint 47.

## Contexto técnico
El repositorio `agent-os` mantiene el desarrollo en la rama `multi-agent` y converge periódicamente hacia `main`. Con 19 commits acumulados desde la release `v1.41.0` (y los nuevos de Sprint 47), se requiere auditar el comportamiento de `promote-to-main.sh`, certificar que los tests no destructivos corran sin fallos antes del avance del ref, y actualizar el roadmap general.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 47 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - Validar `promote-to-main.sh` con flags `--dry-run` o simulación controlada sin alterar working tree activo.
  - Verificar que el test suite `tests/validate-control-plane.sh` incluya aserciones para las nuevas herramientas (`generate-skills-manifest.sh`, `bytebox.sh`).
  - Sincronizar `roadmap.md` reflejando el progreso del sprint y depurando el backlog histórico.
  - Garantizar cero divergencias no controladas entre `multi-agent` y `main`.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/promote-to-main.sh`
- `tests/validate-control-plane.sh`
- `roadmap.md`
- `docs/sprints/sprint-47.md`

## Skills
- `agent-os-scripts`
- `git-gardener`
- `testing-flows`

## Criterios de done
- [x] `promote-to-main.sh` probado y validado con salida JSON determinista.
- [x] `tests/validate-control-plane.sh` ejecutado y 100% verde (0 errores) integrando los artefactos de Sprint 47.
- [x] `scripts/agent/lib/locator-hygiene.sh` 100% limpio.
- [x] `roadmap.md` actualizado con el estado de convergencia.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 17:34 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-251-promote-to-main-hardening
- [x] Lock activo: .agent-session.lock (T-251)
- [x] Sesión cerrada correctamente
