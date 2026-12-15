# Task T-256: Régimen Desatendido A — merge condicional

- **Estado**: PENDIENTE
- **Aprobación**: [APROBADO_EN_PLANNING]
- **Tamaño**: S
- **Dependencias**: ninguna
- **Caja de archivos**:
  - `.agents/skills/orchestrator/SKILL.md`
  - `AGENTS.md`
  - `.agents/workflows/sprint-planning.md`
  - `.agents/workflows/session-start.md`
  - `.agents/tasks/task-256.md`

## Objetivo

Formalizar el **Régimen Desatendido A — merge condicional**: el coordinador puede mergear el PR de una tarea sin OK caso a caso solo si se cumplen todas las condiciones de camino limpio, con fail-closed ante cualquier desviación, puerta de envíos/contactos reales nunca delegada, cierre formal obligatorio (`close-task.sh`: marca ✅ en el sprint file y archiva el task file) antes de despachar la siguiente tarea, e informes por tarea al operador con acta final al cerrar el sprint.

Nota: el título `Handoff directo en régimen Desatendido` de sprint‑49 quedó hecho (handoff sprint‑planning → session‑start, sin pausa manual). Este contrato T‑256 reabre la tarea con el alcance A: merge condicional, cierre obligatorio entre tareas e informes. Se mantiene "Pausa asistida" como aserción del validador y no se altera el handoff ya hecho.

## Criterios de aceptación

- `.agents/skills/orchestrator/SKILL.md` contiene la sección "Régimen Desatendido A — merge condicional" con las seis condiciones copulativas (CI verde, juez PASS, diff dentro de caja/allowlist declarada, sin secretos, sin envíos, sin contactos reales), fail‑closed ante cualquier desviación, puerta de envíos/contactos reales nunca delegada (OK humano explícito), cierre obligatorio con `close-task.sh` antes de despachar la siguiente tarea, cobertura condicional del commit/PR de cierre (solo acta sprint + task file/archivado) e informe por tarea (veredicto primero, enlace PR, evidencia literal, marcas `[H]`/`[I]`/`[S]`) con acta final al cerrar el sprint.
- `AGENTS.md` (principio 7), `.agents/workflows/sprint-planning.md` (invariante de desacoplamiento) y `.agents/workflows/session-start.md` (régimen/merge) quedan alineados con lo anterior, conservando las aserciones que exige `tests/validate-control-plane.sh` (`searxng-client.sh --check`, `única autorización habilitante`, `Pausa asistida`, `Opción D`, `Camino Limpio Desatendido`, `Protocolo Pre-Merge Refinado` y `COMPUERTA OBLIGATORIA INFRANQUEABLE`).
- Verificado por grep que `scripts/agent/close-task.sh` ya marca ✅ en el sprint file (líneas que auto‑marcan `✅ Hecho`) y archiva el task file con `git mv` a `.agents/tasks/_archived/`; no se modifica ningún script.
- `scripts/agent/security-scan.sh` no forma parte del diff (cambio local en otro worktree que no debe mezclarse).
- `bash tests/validate-control-plane.sh` en verde (0 errores); todo el diff dentro de la caja anterior (5 archivos).
