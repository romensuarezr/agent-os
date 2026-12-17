# Sprint 55 — Endurecimiento del Core: Compuertas, CI, Auditoría y Delegación

## Estado
🟡 En curso (aprobado en planning 2026-12-15 por el operador)

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| T-285 | Delegación vía arnés `opencode-dispatch.sh` con modelo del inventario (`tool_ok` ≤7d ∧ fuera de denylist); subagente de sesión fuera de la vía; modo `direct` solo tras parada a humano con autorización registrada; sin modelo `tool_ok` → fail-closed, sin fallback | M | ✅ Hecho | — | `.agents/tasks/task-285.md` |
| T-286 | Una sola ruta a main: `worktree-merge.sh` y `promote-to-main.sh` con `merge-conditional.sh` ligado por SHA (`headRefOid == HEAD`), sin bypasses en staging-gate y `--dry-run` real | L | ✅ Hecho | T-285 | `.agents/tasks/task-286.md` |
| T-286b | Fixture de merge-conditional con `status` real de CheckRun (regresión del parser de T-286) | S | ✅ Hecho | T-286 | `.agents/tasks/task-286b.md` |
| T-287 | Revisor y cierre no autoaprobables: `--mock` y overrides solo en test-mode registrado; `close-task.sh` con verificación previa de juez, sin `git add -A` ciego y `SIN_REVISOR` bloqueante | M | ✅ Hecho | T-286 | `.agents/tasks/task-287.md` |
| T-288 | Juez desacoplado desde la base protegida (`origin/main`) y `--strict` real en `verify-goal.sh` (rechazo de omisiones, diff vacío = FAIL, escáner ausente = FAIL) | M | ✅ Hecho | T-287 | `.agents/tasks/_archived/task-288.md` |
| T-289 | Registro obligatorio de bypasses en `bypass-ledger.jsonl`, despacho con sprint obligatorio y `rm -rf` acotado exclusivamente a subdirectorios de `.worktrees/` | M | ✅ Hecho | T-288 | `.agents/tasks/_archived/task-289.md` |
| T-290 | Runner Python con conteo de tests >0 e inventario único de suites; corregir `test_web_compliance_geo.py` sin punto de entrada | S | ✅ Hecho | — | `.agents/tasks/task-290.md` |
| T-291 | Escáner de seguridad con redacción estricta (`lib/redact.sh`), detección de secretos sin exenciones ciegas de prefijo e ignores estructurados con motivo y caducidad | M | ⬜ Pendiente | T-290 | `.agents/tasks/task-291.md` |
| T-292 | Sincronización honesta: `sync.sh` con exit parcial honesto, ledger no adelantado falsamente y backup preventivo de configuraciones locales | M | ⬜ Pendiente | T-291 | `.agents/tasks/task-292.md` |
| T-293 | Release determinista: rango validado contra tags anteriores, deduplicación de notas de commit y `gh release create` ligado obligatoriamente a `--target <SHA>` de origin/main | M | ⬜ Pendiente | T-292 | `.agents/tasks/task-293.md` |
| T-294 | `sprint-step.sh` determinista, benchmark y enrutamiento `--model auto` con escalera de modelos fijos por proveedor | M | ⬜ Pendiente | T-287 | `.agents/tasks/task-294.md` |
| T-295 | Planning y arranque deterministas | M | ⬜ Pendiente | T-294 | `.agents/tasks/task-295.md` |
| T-296 | CI sin duplicidad | M | ⬜ Pendiente | T-295 | `.agents/tasks/task-296.md` |
| T-297 | Planificación única y arranque único | M | ⬜ Pendiente | T-296 | `.agents/tasks/task-297.md` |

## Notas de planning
- **Origen**: Auditoría de puntos ciegos nº 2 (Issue #52) y corrección de rumbo de delegación al cierre del Sprint 54.
- **Régimen Operativo**: Régimen Desatendido A.
- **Regla vinculante de planificación**: El PR de planning de este sprint lo mergea el operador personalmente en GitHub; el coordinador no lo mergea. El régimen desatendido aplica solo a los PRs de tareas individuales una vez autorizado el sprint en main.
- **Cero despliegue a satélites**: Queda expresamente prohibido desplegar o sincronizar a repositorios satélites hasta que el Sprint 55 esté cerrado y verificado en su totalidad.

