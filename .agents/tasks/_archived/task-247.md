# Task-247: Deduplicación de Inbox en `check-tooling-updates.sh`, Validación Integral del Control Plane y Cierre de Sprint 46

## Objetivo
Evitar que `check-tooling-updates.sh --generate-inbox` regenere borradores ya procesados y archivados en `docs/idea-inbox/_archived/`, incorporar tests deterministas de regresión para todo lo implementado en Sprint 46 (T-243 a T-246) en `tests/validate-control-plane.sh`, sincronizar `roadmap.md` y preparar el cierre del Sprint 46.

## Contexto técnico
Durante el Paso 1c del planning de Sprint 46, `check-tooling-updates.sh --generate-inbox` regeneró `2026-11-29-hermes-v0.23.5.md` y `2026-11-29-infisical-v0.45.15.md` pese a haber sido homologados en T-242 y existir idénticos en `docs/idea-inbox/_archived/`, ensuciando el árbol de trabajo sin seguimiento. Al mismo tiempo, las nuevas capacidades de T-243..T-246 necesitan validaciones deterministas no destructivas en `tests/validate-control-plane.sh`.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 46 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - `scripts/agent/check-tooling-updates.sh`: antes de crear `docs/idea-inbox/YYYY-MM-DD-<tool>-v<version>.md`, comprobar si ya existe cualquier archivo `*-<tool>-v<version>.md` tanto en `docs/idea-inbox/` como en `docs/idea-inbox/_archived/`, omitiendo la creación duplicada con aviso informativo limpio.
  - `tests/validate-control-plane.sh`:
    - Validar `ui-dynamic-audit.sh` (sintaxis, `+x`, `--help`, degradación `SKIP`).
    - Validar sintaxis YAML/composición de `templates/docker/docker-compose.worker.yml` (sin `user: root`/`privileged: true`), existencia de `media-storyboard-gate.md` y `web-structured-data.md`.
    - Validar deduplicación contra `_archived/` en `check-tooling-updates.sh`, cableado de `SECURITY_PASS` en `verify-goal.sh`, modo `--diff` en `security-scan.sh`, modo `--staged` en `design-digest.sh`, y `max_concurrent_workers: 2` en `orchestration-playbooks.yaml`.
  - `roadmap.md` y `docs/sprints/sprint-46.md`: actualizar estado de Sprint 45 y Sprint 46 limpiando entradas ya cerradas de Backlog (`Bloque F`).
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/check-tooling-updates.sh`
- `tests/validate-control-plane.sh`
- `roadmap.md`
- `docs/sprints/sprint-46.md`
- `changelog.md`

## Skills
- `agent-os-scripts`
- `testing-flows`

## Criterios de done
- [x] `check-tooling-updates.sh --generate-inbox` no regenera borradores ya presentes en `docs/idea-inbox/_archived/`.
- [x] `tests/validate-control-plane.sh` pasa al 100% (0 errores) incluyendo las aserciones de Sprint 46.
- [x] `scripts/agent/lib/locator-hygiene.sh` pasa sin literales de infraestructura ni credenciales.
- [x] `roadmap.md` y `docs/sprints/sprint-46.md` reflejan el estado final de cierre.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 13:33 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-247-check-tooling-dedup-and-sprint-close
- [x] Lock activo: .agent-session.lock (T-247)
- [x] Sesión cerrada correctamente
