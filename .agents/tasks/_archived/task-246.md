# Task-246: Aislamiento de Workers en Contenedor No-Root y Bloque F (Storyboard Gate & Datos Estructurados GEO)

## Objetivo
Entregar las plantillas de containerización aislada no-root para workers de ejecución (compromiso Sprint 45 → Sprint 46) junto con las piezas pendientes del Bloque F del roadmap (`media-storyboard-gate.md` y `web-structured-data.md`).

## Contexto técnico
El repositorio ya cuenta con `.agents/rules/global/agent-sandbox.md` que fija el principio no-root, pero carece de plantillas reproducibles en `templates/docker/` que implementen `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, usuario no privilegiado y `tmpfs` acotado para aislar workers. En paralelo, el `roadmap.md` (`## Backlog`) mantiene pendiente el Bloque F del paquete de gobernanza 2026-11-11: compuerta previa de storyboard antes de renders pesados de vídeo y regla global de marcado Schema.org / JSON-LD para proyectos web satélite.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 46 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - `templates/docker/worker-sandbox.Dockerfile`: imagen ligera agnóstica con creación explícita de usuario no-root (`UID 10001`), sin `sudo` ni privilegios elevados, directorio `/workspace` acotado.
  - `templates/docker/docker-compose.worker.yml`: servicio de worker aislado cumpliendo estrictamente `agent-sandbox.md`: `user: "10001:10001"`, `read_only: true`, `cap_drop: [ALL]`, `security_opt: ["no-new-privileges:true"]`, `tmpfs` con `noexec,nosuid`, límites de memoria/PIDs y cero credenciales en claro.
  - `templates/workflows/media-storyboard-gate.md`: plantilla declarativa de compuerta obligatoria con guión de 5–6 fotogramas (escena, duración, copy/voz, asset/referencia, criterio de aprobación) previa a lanzar renders multimedia costosos.
  - `.agents/rules/global/web-structured-data.md`: regla global agnóstica de stack con marcado mínimo obligatorio `Schema.org` / `JSON-LD` (`Organization`, `WebSite`, `BreadcrumbList`, `Article`/`Product`/`FAQPage` según contexto) y validación determinista sin PII ni credenciales.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `templates/docker/worker-sandbox.Dockerfile` (nuevo)
- `templates/docker/docker-compose.worker.yml` (nuevo)
- `templates/workflows/media-storyboard-gate.md` (nuevo)
- `.agents/rules/global/web-structured-data.md` (nuevo)

## Skills
- `rule-creator`
- `doc-maintainer`

## Criterios de done
- [x] `templates/docker/worker-sandbox.Dockerfile` y `docker-compose.worker.yml` cumplen `agent-sandbox.md` (no-root, `read_only`, `cap_drop: ALL`, `no-new-privileges`) y sintaxis YAML válida.
- [x] `templates/workflows/media-storyboard-gate.md` creado con estructura de 5–6 fotogramas y compuerta explícita.
- [x] `.agents/rules/global/web-structured-data.md` creado con frontmatter estándar, reglas JSON-LD/Schema.org y verificación determinista.
- [x] Cero literales de infraestructura privada ni credenciales en los 4 artefactos.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 13:33 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-246-worker-sandbox-and-block-f
- [x] Lock activo: .agent-session.lock (T-246)
- [x] Sesión cerrada correctamente
