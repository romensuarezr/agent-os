# Sprint 54 — Endurecimiento del core: juez fail-closed y merge condicional verificable

## Estado
✅ Completado

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| T-280 | Juez fail-closed: allowlist leída de la base, tocar el task file = violación, caja vacía = FAIL siempre, sin PASS vacuos, binarios no sustituibles por entorno fuera de tests | M | ✅ Hecho | — | `.agents/tasks/task-280.md` |
| T-281 | `--worktree` validado contra registro y gate plan-en-base + dependencias; test de comportamiento del gate | M | ✅ Hecho | — | `.agents/tasks/task-281.md` |
| T-282 | `merge-conditional.sh`: las seis condiciones del Régimen A (§11.1) verificadas en código, fail-closed ante ausencia o evidencia insuficiente | L | ✅ Hecho | T-280 | `.agents/tasks/task-282.md` |
| T-283 | Precedencia §8/§11.1 declarada en la skill orchestrator + flag fail-closed en `promote-to-main.sh` | S | ✅ Hecho | T-282 | `.agents/tasks/task-283.md` |
| T-284 | CI que descubra y corra todas las suites de `tests/` y `tests/ops/` + test de comportamiento de `security-scan.sh` y del gate plan-en-base en CI | M | ✅ Hecho | T-281 | `.agents/tasks/task-284.md` |

## Régimen Operativo del Sprint
- **Régimen**: Desatendida (Régimen A)
- **Orden de Carriles (DAG de dependencias)**:
  - Carril 1: `T-280 → T-282 → T-283` (T-282 consume el contrato de caja/juez de T-280; T-283 cablea `merge-conditional.sh` en promote)
  - Carril 2: `T-281 → T-284` (T-284 corre en CI el test de comportamiento del gate creado en T-281)
- **Sellado en**: 2026-12-15 (Sprint Planning Sprint 54, «A, aprobado»)

## Notas de planning
- Fuente del sprint: auditoría de puntos ciegos en el comentario del PR #40
  (https://github.com/romensuarezr/agent-os/pull/40#issuecomment-7739388739),
  sobre `main@8eca428`. Esta sesión parte de `main@e2081f2` (PR #40 mergeado).
- Alcance = críticos 1–8 de la auditoría + test de comportamiento del gate
  plan-en-base. Quedan fuera, para sprints posteriores: críticos 9–11
  (cobertura/redacción del escáner, `audit-repo.sh`, sync honesto) y los altos/medios.
- Sin despliegue a satélites hasta cerrar el sprint.
- Aprobar el plan no autoriza despachar: primero se materializa este sprint
  (este fichero + research + tasks) y se mergea a `main`; solo entonces se
  despacha la primera tarea de cada carril.
- Concurrencia C=2 (playbooks): Carril 1 y Carril 2 en paralelo; ante saturación,
  degradación secuencial. Cierre formal con `close-task.sh` tras cada merge,
  antes de despachar la siguiente tarea del carril.
- Puertas nunca delegadas: envíos y contactos reales siempre exigen OK humano
  explícito caso a caso (§11.1). Este sprint no toca envíos ni contactos.

## Acta de cierre — Sprint 54 (2026-12-15)

- **Resultado**: 5/5 tareas completadas (T-280 → T-284), CI en verde en los tres jobs (`Hygiene`, `Control Plane`, `Suites (discovery)`), juez `verify-goal.sh --strict` PASS en cada PR.
- **Críticos cerrados (auditoría PR #40)**: 1–8, incluido el test de comportamiento del gate plan-en-base (T-281) corriendo en CI.
- **Corrección de rumbo aplicada en T-284**: cero exclusiones en el job Suites. Las 6 suites rojas solo-en-CI y las 2 preexistentes se diagnosticaron (entorno CI-like: HOME vacío, sin `init.defaultBranch`, sin `gh` autenticado, sin config de opencode; Bash 5.3/imagen ubuntu-26.04) y se arreglaron en la suite, el workflow o el script bajo prueba, con la caja ampliada y sellada en la base (PRs #50 y #51).
- **Deuda registrada antes de cerrar**: mejora de delegación como T-285 del Sprint 55 — arnés con modelo del inventario, no subagente de sesión; modo `direct` solo tras parada a humano (`.agents/tasks/task-285.md`, `docs/sprints/sprint-55.md`).
- **Release**: 1.49.0 (ver `changelog.md` y GitHub Release).
