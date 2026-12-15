# Research Sprint 54 — Endurecimiento del core

> Fecha: 2026-12-15
> Fuente: auditoría de puntos ciegos del PR #40
> (https://github.com/romensuarezr/agent-os/pull/40#issuecomment-7739388739)
> sobre `main@8eca428`; sesión de planning sobre `main@e2081f2`.
> Investigación web externa no requerida: tareas de alcance puramente interno/core.
> SearXNG inactivo en planning (`searxng-client.sh --check` → rc=2, inalcanzable);
> scout sin repos/paquetes relevantes → desarrollo a medida justificado en las 5 tareas.

## Descubrimientos Scout (por tarea)

### T-280
- Scout: sin repos relevantes (≥500⭐) para juez fail-closed en bash.
- Decisión: desarrollo a medida sobre `verify-goal.sh` (431 líneas). La lógica existe;
  el defecto es de semántica (ausencia = permiso), no de ausencia de código.

### T-281
- Scout: sin resultados aplicables.
- Decisión: desarrollo a medida. El gate plan-en-base ya existe en
  `worktree-dispatch.sh:289`; falta aplicarlo también a `--worktree` dado y testearlo.

### T-282
- Scout: sin aplicables (`tailwind-merge` y similares son falsos positivos por nombre).
- Decisión: script nuevo `merge-conditional.sh`, determinista, $0 tokens, que consume
  la salida de `verify-goal.sh` (T-280) y GitHub (`gh`).

### T-283
- Scout: no aplica (documentación + un flag).
- Decisión: precedencia declarada en la skill y guarda en `promote-to-main.sh`.

### T-284
- Scout: sin aplicables.
- Decisión: descubrimiento determinista de suites en CI (`tests/test-*.sh`,
  `tests/ops/test_*`, `tests/validate-control-plane.sh`) más los tests de
  comportamiento ya creados por T-257 (`tests/test-security-scan.sh`, existe pero
  CI no lo corre) y por T-281 (gate plan-en-base).

## Investigación Técnica y Fuentes

### T-280 — Juez fail-closed
- Activo interno: `scripts/agent/verify-goal.sh:280-292` — sin allowlist y sin
  `--strict`, `ALLOWLIST_PASS=true` y `VIOLATIONS=()` (PASS vacuo).
- Activo interno: `scripts/agent/verify-goal.sh:188-224` — la allowlist se lee del
  working tree (`.agent-session.lock` o task file local editable por el worker).
- Activo interno: `scripts/agent/opencode-dispatch.sh:701,705` — el juez se invoca
  con `--fast --allow-dirty` (sin `--strict`) y el binario es sustituible vía
  `VERIFY_GOAL_BIN` (misma familia: `WORKTREE_DISPATCH_BIN`).
- Patrón adoptado: allowlist desde la base (`git show $BASE_REF:$TASK_REL`), task file
  en el diff = violación, caja vacía = FAIL siempre, `VERIFY_GOAL_BIN` ignorado fuera
  de tests (guardia `AGENT_OS_TEST_MODE=1`-style o ruta bajo `tests/`).

### T-281 — `--worktree` validado + gate plan-en-base
- Activo interno: `scripts/agent/opencode-dispatch.sh:436` — si hay `--worktree`,
  se salta entera la creación vía `worktree-dispatch.sh` y sus guardias.
- Activo interno: `scripts/agent/worktree-dispatch.sh:289` — gate plan-en-base +
  dependencias (tarea y research presentes en `$BASE`, dependencias ✅ en sprint).
- Activo interno: registro de despachos en `.agents/context/dispatched.jsonl`
  (`worktree-dispatch.sh:33`, `WORKTREE_REGISTRY`).
- Patrón adoptado: con `--worktree` dado, exigir entrada en el registro que case
  task_id + ruta resuelta (`pwd -P`) y reaplicar el gate plan-en-base.

### T-282 — `merge-conditional.sh`
- Activo interno: skill orchestrator §11.1 — seis/siete condiciones en prosa
  (CI verde, juez PASS con test del comportamiento, test en verde, diff en caja,
  sin secretos, sin envíos, sin contactos reales). Ningún script las verifica.
- Patrón adoptado: script nuevo que emite PASS solo si TODAS las condiciones tienen
  evidencia comprobable; ausencia de evidencia = FAIL con la condición nombrada.

### T-283 — Precedencia §8/§11.1
- Activo interno: skill orchestrator §8.2 («nunca ejecutar `/promote` desatendido»)
  vs §11.1 (merge sin OK caso a caso en camino limpio). `promote-to-main.sh` ya
  exige `--decision-gate-approved` solo para `staging-gate` (línea 311).
- Patrón adoptado: §11.1 tiene precedencia para merges cubiertos por
  `merge-conditional.sh` en Régimen A; §8.2 sigue mandando fuera de ese camino.
  Flag fail-closed en promote: sin veredicto de merge-conditional o sin
  `--decision-gate-approved`, no promociona a `main` de forma desatendida.

### T-284 — CI completa + tests de comportamiento
- Activo interno: `.github/workflows/agent-os-hygiene.yml` — CI corre solo
  `bash -n`, escaneo de secretos acotado, `tests/test-opencode-dispatch.sh` y
  `tests/validate-control-plane.sh`. Fuera: `tests/test-*.sh` restantes y todo `tests/ops/`.
- Activo interno: `tests/test-security-scan.sh` (T-257) existe con fixtures
  rojo→verde pero CI no lo ejecuta — la causa raíz del merge incompleto del #37.
- Patrón adoptado: job/step de descubrimiento que enumera suites y falla si una
  suite nueva no queda cubierta; incluir explícitamente `test-security-scan.sh`
  y el test del gate plan-en-base de T-281.
