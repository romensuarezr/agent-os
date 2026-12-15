# Task-283: Precedencia §8/§11.1 en la skill + flag fail-closed en `promote-to-main.sh`

## Objetivo

Cerrar el crítico 6 de la auditoría del PR #40: eliminar la contradicción entre
§8.2 («nunca ejecutar `/promote` desatendido») y §11.1 (merge sin OK caso a caso
en Régimen A) declarando la precedencia, y hacerla cumplir en código.

## Contexto técnico

- Skill orchestrator §8.2: Decision Gate mandatorio antes de `/promote`, sin matiz.
- Skill orchestrator §11.1: merge del PR de tarea sin OK caso a caso si se cumplen
  todas las condiciones, cubierto por la autorización macro de planning.
- `promote-to-main.sh:311`: hoy solo exige `--decision-gate-approved` para
  `staging-gate`; el camino directo a `main` no pide ninguna compuerta.
- T-282 crea `merge-conditional.sh` como evidencia reutilizable.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 54 / 2026-12-15 («A, aprobado», Régimen A)
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Precedencia declarada al inicio de §8.2 y referenciada en §11.1: §11.1 tiene
    precedencia SOLO para merges cubiertos por `merge-conditional.sh` en PASS
    dentro de un sprint con Régimen A sellado; fuera de ese camino manda §8.2
    (Decision Gate humano previo).
  - `promote-to-main.sh`: promover a `main` sin `--decision-gate-approved` exige
    veredicto PASS de `merge-conditional.sh` para la tarea/PR implicado; sin esa
    evidencia → FAIL fail-closed con mensaje accionable. `--decision-gate-approved`
    sigue siendo la vía humana válida en cualquier caso.
  - `--dry-run` muestra qué compuerta se aplicó (gate humano vs merge-conditional).
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `.agents/skills/orchestrator/SKILL.md` (precedencia §8.2/§11.1)
- `scripts/agent/promote-to-main.sh`
- `tests/test-promote-precedence.sh` (nuevo) o suite existente de promote en
  `tests/validate-control-plane.sh` + `tests/ops/test_satellite_integration_profiles.py`
- `tests/validate-control-plane.sh` (ampliación sellada 2026-12-15 por el coordinador: registra la suite nueva como check 43/43 y añade `--decision-gate-approved` a las invocaciones históricas a `main` del check 20, cuya semántica de merge no cambia)
- `changelog.md`
- `.agents/tasks/task-283.md`

## Dependencias

- **Dependencias**: T-282

## Criterios de done

- [ ] Test rojo→verde: promote a `main` sin gate ni merge-conditional → FAIL.
- [ ] Test: promote a `main` con merge-conditional PASS (fixture) → procede.
- [ ] Test: promote con `--decision-gate-approved` → procede como hasta ahora.
- [ ] Test: `staging-gate` sigue exigiendo `--decision-gate-approved` (sin regresión).
- [ ] La skill declara la precedencia en §8.2 y la referencia desde §11.1.
- [ ] `tests/validate-control-plane.sh` en verde; sin regresiones.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING — 2026-12-15, «A, aprobado»
- [ ] Deliberación técnica (`deliberate-plan.sh`) — la ejecuta el coordinador en el despacho
