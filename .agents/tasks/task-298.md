# Task-298: session-start como puerta única con evidencia

## Objetivo
Script determinista de arranque que devuelve JSON 1 línea: rol, sprint, régimen, siguiente tarea, regla de despacho. Rol declarado, coordinador no implementa. Informe y confirmación antes de trabajar. Norma única frente a regla de 3 archivos. Check de origin en check-session.sh consumido por sprint-planning.

## Caja de archivos
- scripts/agent/session-start.sh
- scripts/agent/check-session.sh
- .agents/workflows/session-start.md
- tests/test-session-start.sh

## Criterios
- [ ] Script session-start.sh devuelve JSON en una línea con rol, sprint, régimen, siguiente tarea y regla de despacho — test: `bash tests/test-session-start.sh`
- [ ] Rol declarado en JSON; coordinador no implementa lógica — test: `bash tests/test-session-start.sh --role-check`
- [ ] Informe de situación y confirmación antes de trabajar — test: `bash tests/test-session-start.sh --confirm`
- [ ] Norma única frente a la regla de 3 archivos — test: `bash tests/test-session-start.sh --single-norm`
- [ ] Check de origin en check-session.sh consumido también por sprint-planning — test: `bash tests/test-session-start.sh --origin-check`

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 56 / 2026-12-18
- **Aprobado por**: Humano (Operador) — régimen Tarea a tarea (Clásico)
- **Decisiones e interfaces selladas**: session-start.sh emite JSON de una línea (rol, sprint, régimen, siguiente tarea, regla de despacho); rol declarado, el coordinador no implementa; informe y confirmación antes de trabajar; norma única sustituye a la regla de 3 archivos; check de origin en check-session.sh consumido también por sprint-planning.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Dependencias
—
