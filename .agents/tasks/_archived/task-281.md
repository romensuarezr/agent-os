# Task-281: `--worktree` validado contra registro y gate plan-en-base + test de comportamiento

## Objetivo

Cerrar el crítico 3 de la auditoría del PR #40: un `--worktree` dado a mano ya no
salta las guardias de despacho; debe estar registrado y pasar el gate plan-en-base.
Además, el gate plan-en-base (hoy sin test) queda con test de comportamiento.

## Contexto técnico

- `scripts/agent/opencode-dispatch.sh:436`: con `--worktree`, se salta entera la
  creación vía `worktree-dispatch.sh` y sus guardias (sprint, plan-en-base, disco).
- `scripts/agent/worktree-dispatch.sh:289`: gate plan-en-base + dependencias ya
  implementado para el camino normal; sin test de comportamiento.
- Registro de despachos: `.agents/context/dispatched.jsonl`
  (`worktree-dispatch.sh:33`, `WORKTREE_REGISTRY`).
- `WORKTREE_DISPATCH_BIN` sustituible por entorno (`opencode-dispatch.sh:437`):
  misma guardia que T-280 para binarios fuera de tests.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 54 / 2026-12-15 («A, aprobado», Régimen A)
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Con `--worktree` dado: resolver ruta con `pwd -P` y exigir una entrada en el
    registro cuyo `task_id` y `worktree_path` coincidan; sin entrada → error claro
    y salida ≠ 0 antes de lanzar el worker.
  - Reaplicar el gate plan-en-base (task file + research presentes en la base) y el
    de dependencias cerradas antes de ejecutar en ese worktree.
  - Extraer el gate a una fuente única reutilizable si `worktree-dispatch.sh` ya lo
    contiene inline (función compartida en `scripts/agent/lib/` o invocación);
    prohibido duplicar la lógica en dos sitios.
  - `WORKTREE_DISPATCH_BIN` ignorado fuera de tests (misma guardia que T-280).
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/opencode-dispatch.sh`
- `scripts/agent/worktree-dispatch.sh` (solo extracción del gate si aplica)
- `scripts/agent/lib/` (nuevo helper compartido, solo si se extrae el gate)
- `scripts/agent/lib/plan-gate.sh` (precisión sellada 2026-12-15 por el coordinador: el helper extraído; la entrada `scripts/agent/lib/` de arriba es directorio y el juez la trata como prefijo)
- `tests/test-worktree-gate.sh` (nuevo; o sufijo existente en `tests/ops/` si encaja mejor)
- `tests/validate-control-plane.sh` (solo si registra la suite nueva)
- `changelog.md`
- `.agents/tasks/task-281.md`

## Dependencias

- **Dependencias**: —

## Criterios de done

- [ ] Test rojo→verde: `--worktree` no registrado → despacho abortado, exit ≠ 0.
- [ ] Test: `--worktree` registrado pero plan ausente en la base → abortado.
- [ ] Test: dependencia declarada no cerrada (✅ ausente en sprint) → abortado.
- [ ] Test: `--worktree` registrado y plan en base → despacho procede (dry-run).
- [ ] El gate tiene una única fuente de verdad (sin copia en dos scripts).
- [ ] `tests/validate-control-plane.sh` en verde; sin regresiones.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING — 2026-12-15, «A, aprobado»
- [ ] Deliberación técnica (`deliberate-plan.sh`) — la ejecuta el coordinador en el despacho
