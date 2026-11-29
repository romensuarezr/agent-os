# Task-245: Auditoría Dinámica de UIs Públicas con Playwright & `@axe-core/playwright` (`ui-dynamic-audit.sh`)

## Objetivo
Implementar `scripts/agent/ui-dynamic-audit.sh` como utilidad determinista complementaria a `security-scan.sh` para ejecutar comprobaciones dinámicas headless de accesibilidad (WCAG via `@axe-core/playwright`) y renderizado sobre UIs públicas, conectándola con las skills de frontend.

## Contexto técnico
Como compromiso explícito del cierre de Sprint 45 → Sprint 46, se acordó evaluar e integrar pruebas dinámicas con Playwright y `axe-core`. La prospección OSS (`scout.sh`) y búsqueda en SearXNG confirmaron `@axe-core/playwright` (v4.14.1) como estándar de facto bajo licencia permisiva. El script debe mantener el principio de cero dependencias obligatorias en el core: utilizar Playwright/`@axe-core/playwright` cuando existan en el proyecto objetivo o entorno Node, y degradar explícitamente a `SKIP` (`exit 0`, nunca falso `PASS`) en entornos sin navegador headless o sin conectividad.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 46 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - Crear `scripts/agent/ui-dynamic-audit.sh` con permisos `+x`, compatible Linux/macOS y ayuda estándar (`lib/cli-help.sh`):
    - Flags obligatorios: `--url <URL>`, `--path <DIR>` (opcional para resolver `node_modules` del proyecto satélite), `--strict` (falla ante violaciones `serious`/`critical` o errores de consola), `--json`, `--timeout <SEG>`, `-h/--help`.
    - Comprobaciones dinámicas cuando Playwright y `@axe-core/playwright` están presentes y la URL responde:
      1. Carga HTTP / estado de renderizado sin excepciones de consola no capturadas (`pageerror`).
      2. Análisis WCAG A/AA con `@axe-core/playwright` reportando conteo por impacto (`critical`, `serious`, `moderate`, `minor`).
    - Degradación explícita (`SKIP`, código `0` salvo `--require-tools`) cuando falte Node, Playwright, `@axe-core/playwright` o la URL no sea accesible.
  - Actualizar `.agents/skills/ui-critique/SKILL.md` y `.agents/skills/web-compliance/SKILL.md` integrando el uso de `ui-dynamic-audit.sh`.
  - Registrar `scripts/agent/ui-dynamic-audit.sh` en la tabla CLI de `AGENTS.md`.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/ui-dynamic-audit.sh` (nuevo)
- `.agents/skills/ui-critique/SKILL.md`
- `.agents/skills/web-compliance/SKILL.md`
- `AGENTS.md`

## Skills
- `ui-critique`
- `web-compliance`
- `agent-os-scripts`

## Criterios de done
- [x] `scripts/agent/ui-dynamic-audit.sh` creado (+x), con `--help`, `--url`, `--path`, `--strict`, `--json`, `--timeout`.
- [x] Degrada limpiamente a estado `SKIP` sin falsos positivos si faltan dependencias headless o URL inalcanzable.
- [x] `.agents/skills/ui-critique/SKILL.md` y `.agents/skills/web-compliance/SKILL.md` documentan la invocación de la nueva herramienta.
- [x] `AGENTS.md` incluye `scripts/agent/ui-dynamic-audit.sh` en la tabla de herramientas CLI.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 13:33 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-245-ui-dynamic-audit-playwright-axe
- [x] Lock activo: .agent-session.lock (T-245)
- [ ] Sesión cerrada correctamente
