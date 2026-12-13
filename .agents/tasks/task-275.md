# Task T-275 — Ejecutor determinista OpenCode (`opencode-dispatch.sh`)

## Estado
⬜ Pendiente

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 53 / 2026-12-13
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Script `scripts/agent/opencode-dispatch.sh` (executable `+x`, Bash + Python stdlib, coste $0 de tokens en control).
  - Flags: `--task-id <ID>`, `--model <provider/model>`, `--prompt-file <ruta>` (o `--instruction <texto>`), `--worktree <ruta>` (opcional: si no se pasa, invoca `worktree-dispatch.sh`), `--inventory <ruta>` (default `.agents/config/model-inventory.yaml`), `--denylist <ruta>` (default `.agents/config/model-denylist.yaml`), `--max-age-days <N>` (default `7`), `--timeout <seg>` (default `300`), `--max-attempts <N>` (default `3`), `--log-dir <ruta>`, `--dry-run`, `--json`, `--allow-dirty`, `--skip-judge`.
  - **Validación de inventario antes de delegar (fail-closed)**:
    1. Archivo existe y `generated_at` tiene antigüedad `< max_age_days` (si no, aborta `exit 20` con error `INVENTORY_STALE`).
    2. El modelo `<provider/model>` NO está en `denylist` (si está, aborta `exit 21` `MODEL_DENYLISTED`).
    3. El modelo existe en el inventario con `probe.status == "tool_ok"` y `probe.age_days < max_age_days` (si no, aborta `exit 22` `MODEL_NOT_ALLOWED`).
  - **Ejecución**:
    - Construye instrucción con contrato de la task (`.agents/tasks/task-<ID>.md`) + instrucción adicional.
    - Lanza `timeout <seg> opencode run -m <provider/model> "<prompt>"` dentro del worktree.
    - Captura salida literal stdout+stderr por intento en `<log-dir>/attempt-<N>.log`.
    - Mide latencia (`duration_s`) y detecta fallos de tool calls si aparecen en el log.
  - **Juez y bucle de corrección**:
    - Tras cada intento, ejecuta `bash scripts/agent/verify-goal.sh --task-id <ID> --fast --allow-dirty --json`.
    - Si `PASS` (exit 0) → termina `exit 0` con JSON de resultado.
    - Si `FAIL` y `attempt < max_attempts` → reenvía la salida LITERAL del juez como instrucción de corrección en el siguiente intento.
    - Si `FAIL` tras `max_attempts` (3) → termina con `status: GATE_REQUIRED` (`exit 30`, circuit breaker).
  - Tests unitarios deterministas sin red en `tests/test-opencode-dispatch.sh` (validando frescura, denylist, no-tool_ok, dry-run y bucle de 3 FAIL con stubs de `opencode` y `verify-goal.sh`).
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
- `scripts/agent/opencode-dispatch.sh`
- `tests/test-opencode-dispatch.sh`

## Criterios de aceptación
1. Allowlist leída dinámicamente de `model-inventory.yaml` + `model-denylist.yaml` (cero listas hardcodeadas).
2. Bloquea inventario caducado (`>7d`), modelos en denylist y modelos sin `tool_ok` vigente.
3. Captura salida literal por intento y reenvía salida literal del juez en FAIL hasta 3 intentos → `GATE_REQUIRED`.
4. `tests/test-opencode-dispatch.sh` pasa al 100% en local sin red.
