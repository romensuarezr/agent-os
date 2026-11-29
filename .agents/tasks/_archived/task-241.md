# Task-241: Corrección de Anomalías del Harness del Core (Rutas `file:///`, Inventory Check Hot-Folders, Sanitización de Digests)

## Objetivo
Corregir los defectos de funcionamiento detectados en las herramientas bash del core (`close-task.sh`, `inventory-check.sh`, `generate-digest.sh`) y eliminar la deriva documental entre la documentación y el suite real de tests.

## Contexto técnico
Durante el diagnóstico operativo de Sprint 45 se identificaron tres fallos reproducibles en el harness:
1. `close-task.sh`: Al actualizar la tabla del sprint, la expresión regular para reescribir enlaces no contempla rutas prefijadas con `file:///`, produciendo enlaces corruptos como `file:///.agents/tasks/task-233.md`.
2. `inventory-check.sh`: La regex `HOT_FOLDER_REGEX` (`[^/]+/[^/]+`) evalúa rutas absolutas en lugar de relativas al workspace, clasificando erróneamente `/orca/workspaces` como hot folder y disparando innecesariamente `generate-digest.sh`.
3. `generate-digest.sh`: Cuando el origen git es SSH (ej. `git@github.com-romen:...`), intenta un `curl` POST a `gitingest.com` que se bloquea o falla, además de suponer un riesgo de fuga de nombres de carpetas privadas a servicios externos.
4. Documentación: `AGENTS.md` menciona `16/16` pruebas de control plane cuando el suite real actual cuenta con `38/38` aserciones; `sprint-planning.md` contiene residuos de sprint 27.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 45 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - `close-task.sh`: Robustece la sustitución de enlaces en la tabla del sprint para soportar tanto enlaces relativos (`.agents/...`) como absolutos (`file:///...`), preservando el formato canónico markdown.
  - `inventory-check.sh`: Normalizar las rutas relativas al workspace antes de evaluar `HOT_FOLDER_REGEX`, asegurando que no se dispare por la ruta base del sistema de archivos.
  - `generate-digest.sh`: Deshabilitar llamadas remotas no autorizadas a `gitingest.com` por defecto, forzando modo digest 100% local y determinista ($0 tokens, zero-leak).
  - `AGENTS.md` y `.agents/workflows/sprint-planning.md`: Sincronizar recuentos de tests y limpiar referencias obsoletas.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/close-task.sh`
- `scripts/agent/inventory-check.sh`
- `scripts/agent/generate-digest.sh`
- `AGENTS.md`
- `.agents/workflows/sprint-planning.md`
- `tests/validate-control-plane.sh`

## Criterios de done
- [x] `close-task.sh` actualiza enlaces en la tabla del sprint correctamente sin romper URLs con `file:///`.
- [x] `inventory-check.sh` no clasifica rutas del sistema (`/orca/...` o `/home/...`) como hot folders.
- [x] `generate-digest.sh` genera el digest en modo estrictamente local sin colgarse ni realizar peticiones de red externas por defecto.
- [x] `AGENTS.md` y workflows alineados con el recuento real de tests (38/38).
- [x] Suite `validate-control-plane.sh` pasa 38/38 (o más) en verde.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `SIN_REVISOR` (offline fallback verificado $0 tokens)
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 11:38 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: multi-agent
- [x] Lock activo: no
- [x] Sesión cerrada correctamente
