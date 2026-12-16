# Task-289: Registro vinculante de bypasses, saneamiento de worktrees y robustez de despacho

## Objetivo

Establecer un registro obligatorio y verificable para cualquier excepción o bypass
(`--force-adhoc`, `--skip-verify`, etc.) a través de un ledger dedicado. Asegurar
que `worktree-dispatch.sh` requiera sprint activo, acote `rm -rf` a rutas válidas y
verifique ancestros en `origin/main`. Endurecer `opencode-dispatch.sh` contra denylist
y estados corruptos de worktrees.

## Contexto técnico

- Puntos ciegos C7, C8 y C9 del Issue #52.
- `worktree-dispatch.sh`: ausencia de sprint-*.md no bloquea; `--force-adhoc` sin log; `rm -rf` peligroso con `--force --path`.
- `opencode-dispatch.sh`: registro JSONL no contrastado con `git worktree list`; `AGENT_OS_TEST_MODE=1` no auditado; denylist saltable.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - Creación de biblioteca `scripts/agent/lib/log-bypass.sh` para escribir entradas inmutables en `.agents/context/bypass-ledger.jsonl`.
  - `worktree-dispatch.sh` exige sprint activo o `--force-adhoc` registrado con justificación obligatoria.
  - `rm -rf` acotado exclusivamente a rutas verificadas bajo `.worktrees/`.
  - `opencode-dispatch.sh` sincroniza y audita contra `git worktree list` y asegura la denylist de modelos de la base.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/worktree-dispatch.sh`
- `scripts/agent/opencode-dispatch.sh`
- `scripts/agent/lib/log-bypass.sh`
- `tests/test-worktree-dispatch.sh`
- `scripts/agent/validate-sprint-planning.sh`
- `tests/test-validate-sprint-planning.sh`
- `.github/workflows/ci.yml`
- `tests/validate-control-plane.sh`
- `scripts/agent/close-task.sh`
- `tests/test-close-task-override.sh`
- `.agents/tasks/task-289.md`

> El task file figura en la caja solo como contrato: no se modifica durante la
> implementación. Los tests deben usar un ledger temporal vía
> `BYPASS_LEDGER_FILE` y no escribir el ledger real
> `.agents/context/bypass-ledger.jsonl`.

## Dependencias

- **Dependencias**: T-288

## Criterios de done

- [ ] `scripts/agent/lib/log-bypass.sh` creado y probado.
- [ ] Todo bypass (`--force-adhoc`, `--skip-verify`, etc.) asienta registro en `bypass-ledger.jsonl`.
- [ ] `worktree-dispatch.sh` rechaza despacho sin sprint salvo bypass registrado con `--reason` no vacío.
- [ ] Rutas de borrado restringidas a subdirectorios canónicos de `.worktrees/`.
- [ ] `opencode-dispatch.sh` valida worktrees activos y denylist de la base.
- [ ] Test determinista en `tests/test-worktree-dispatch.sh` verifica el ledger de bypass.
- [ ] Corte por intentos fail-closed: al agotar `--max-attempts` devuelve `GATE_REQUIRED` con diagnóstico y opciones numeradas (1. redespachar con otro modelo, 2. inspeccionar log, 3. parar y escalar), sin seguir reintentando.
- [ ] Estado de cauce en un solo JSON: tarea, carril, compuerta actual y siguiente paso esperado.
- [ ] `close-task.sh` admite `--override-reason "<motivo>"` solo para deliberación `SIN_REVISOR`: exige motivo no vacío, asienta el bypass en el ledger vía `lib/log-bypass.sh` y lo incluye en el commit; sin el flag, `SIN_REVISOR` sigue bloqueando.
- [ ] Ampliación: `validate-sprint-planning.sh` falla si falta sprint file, research, task file declarado o entrada en roadmap; `tests/test-validate-sprint-planning.sh` lo reproduce en rojo→verde; CI lo ejecuta en PRs que toquen `docs/sprints/` o `.agents/tasks/`.
- [ ] `tests/test-worktree-dispatch.sh` cubre ledger, rechazo sin sprint, `rm -rf` fuera de `.worktrees/`, worktree no registrado y denylist.
- [ ] `tests/test-close-task-override.sh` cubre el bloqueo sin flag y el cierre con flag+motivo registrado en ledger (fixture de repo desechable).

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`)

## Ampliación (2026-12-15, operador): compuerta de materialización

La planificación del Sprint 55 llegó al PR sin `sprint-55-research.md`
y el CI pasó igual: el gate plan-en-base comprueba el research al
despachar, no al planificar. Añadir un validador determinista de
planificación que falle si falta el sprint file, el research, algún
task file declarado o la entrada en roadmap, ejecutado en CI sobre
PRs que toquen `docs/sprints/` o `.agents/tasks/`, con test
rojo→verde que reproduzca esta omisión.

## Caja y criterios de la ampliación de materialización

La caja canónica de la sección «Caja de archivos» ya incorpora los archivos de
esta ampliación; esa sección es la única allowlist que lee el juez.

Criterios: el validador falla si falta sprint file, research, algún
task file declarado o la entrada en roadmap; corre en CI sobre PRs
que toquen docs/sprints/ o .agents/tasks/; test rojo→verde que
reproduce la omisión del research en la planificación del Sprint 55.


## Override declarado (2026-12-16)

Todo override de compuerta —p. ej. cierre con SIN_REVISOR aprobado
por el operador— es mecanismo declarado: flag con motivo
obligatorio, registrado en el ledger de bypasses y en el commit.
Nada de descubrir el mecanismo leyendo el script.

Implementación: `close-task.sh --override-reason "<motivo>"` (solo para
`SIN_REVISOR`, motivo no vacío, entrada en ledger y nota en el commit) y
`worktree-dispatch.sh --force-adhoc --reason "<motivo>"`.


## Herramientas de cauce (2026-12-16)

- Corte por intentos: tras N exploraciones sin avance, parada a
  humano con diagnóstico, no seguir dando vueltas.
- Estado de cauce visible: un solo comando que diga tarea,
  carril, compuerta actual y siguiente paso esperado.
- Toda parada a humano con opciones numeradas y recomendación.

Implementación en el JSON de `opencode-dispatch.sh`: `lane`, `gate`,
`next_step` y `options` numeradas cuando el estado es `GATE_REQUIRED`;
`--max-attempts` corta en seco y no reintenta tras el límite.
