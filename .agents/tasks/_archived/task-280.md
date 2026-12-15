# Task-280: Juez fail-closed — allowlist desde la base, sin PASS vacuos, binarios no sustituibles

## Objetivo

Cerrar los críticos 1, 2 y 4 de la auditoría del PR #40 en `verify-goal.sh` y su
invocación desde `opencode-dispatch.sh`: la ausencia de allowlist, de runner o de
base deja de ser un PASS y pasa a ser un FAIL con mensaje claro.

## Contexto técnico

- `scripts/agent/verify-goal.sh:280-292`: sin allowlist y sin `--strict`,
  `ALLOWLIST_PASS=true`, `VIOLATIONS=()` — PASS vacuo.
- `scripts/agent/verify-goal.sh:188-224`: allowlist leída del working tree editable
  (`.agent-session.lock` / task file local) — el worker puede ampliar su propia caja.
- `scripts/agent/opencode-dispatch.sh:701,705`: juez invocado con `--fast --allow-dirty`
  sin `--strict`; binario sustituible con `VERIFY_GOAL_BIN=/bin/true`.
- Misma familia: `WORKTREE_DISPATCH_BIN` en `opencode-dispatch.sh:437` (se endurece en
  T-281 o aquí si comparte guardia; declarar en el informe).

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 54 / 2026-12-15 («A, aprobado», Régimen A)
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Allowlist leída de la base: `git show $BASE_REF:<task_rel>` (fallback explícito y
    ruidoso si la base no tiene el task file → FAIL, no lectura del working tree).
  - Si el diff toca el propio task file (`.agents/tasks/task-<ID>.md`) → violación.
  - Caja vacía = FAIL siempre (con o sin `--strict`); `--strict` queda como compat,
    ya no como interruptor de la guarda. `--allow-dirty` no degrada la caja.
  - Sin runner de tests detectable o sin base resoluble = FAIL (nada de PASS vacuos).
  - `VERIFY_GOAL_BIN` (y análogos) ignorados fuera de tests: solo se honran bajo
    `AGENT_OS_TEST_MODE=1` o si la ruta resuelta vive bajo `tests/`; en caso contrario
    se usa el script del repo y se deja constancia en el log.
  - `opencode-dispatch.sh`: el juez se invoca con `--strict` siempre.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/verify-goal.sh`
- `scripts/agent/opencode-dispatch.sh`
- `tests/test-verify-goal-fail-closed.sh` (nuevo)
- `tests/test-opencode-dispatch.sh` (ampliación sellada 2026-12-15 por el coordinador: declara `AGENT_OS_TEST_MODE=1` para que sus stubs `VERIFY_GOAL_BIN`/`WORKTREE_DISPATCH_BIN` sean honrados por la guarda; sin este ajuste la suite rompe en CI al ignorarse los stubs)
- `tests/validate-control-plane.sh` (solo si registra la suite nueva)
- `.agents/skills/orchestrator/SKILL.md` (solo la línea de `/judge` si cambia la firma)
- `changelog.md`
- `.agents/tasks/task-280.md`

## Dependencias

- **Dependencias**: —

## Criterios de done

- [ ] Test rojo→verde: worker que amplía su caja en el working tree → FAIL.
- [ ] Test: diff que toca el task file de la propia tarea → FAIL.
- [ ] Test: sin allowlist declarada → FAIL con y sin `--strict`.
- [ ] Test: `VERIFY_GOAL_BIN=/bin/true` fuera de tests → ignorado, juez real ejecutado.
- [ ] Test: `opencode-dispatch.sh` invoca al juez con `--strict` (dry-run o inspección).
- [ ] `tests/validate-control-plane.sh` en verde; sin regresiones en suites existentes.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING — 2026-12-15, «A, aprobado»
- [ ] Deliberación técnica (`deliberate-plan.sh`) — la ejecuta el coordinador en el despacho
