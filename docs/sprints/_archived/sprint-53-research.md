# Research Sprint 53

> Fecha: 2026-12-13
> Fuentes: Scout OSS (`scripts/agent/scout.sh`) + Activos internos del repositorio (`model-inventory.yaml`, `opencode-models-cleanup.py`, `worktree-dispatch.sh`, `verify-goal.sh`, `orchestration-playbooks.yaml`, `orchestrator/SKILL.md`).
> Nota: Investigación web externa no requerida: los componentes se construyen sobre la CLI local `opencode v2.5.1` y los scripts propios del core.

## Descubrimientos Scout (por tarea)

### T-274 (Inventario vivo y auditoría de exclusiones)
- Activo interno ya existente: `scripts/ops/opencode-models-cleanup.py` soporta `--inventory-out` (L1055, L1404–L1412) y `--probe-max-age` (`7.0`, L1064).
- **Decisión**: Reutilizar `opencode-models-cleanup.py`, sin añadir dependencias externas. **Desarrollo a medida justificado** para la denylist y política de exclusión declarativa.

### T-275 (Ejecutor determinista `opencode-dispatch.sh`)
- `scout.sh "opencode cli worktree delegation runner"` devolvió `@visulima/find-ai-runner` (v1.0.2), `@vitest/runner` (v4.1.11) y `env-runner` (v0.3.11).
- Ninguno integra `worktree-dispatch.sh`, `verify-goal.sh --fast`, allowlists YAML de `agent-os` ni circuit breaker de 3 intentos.
- **Decisión**: **Desarrollo a medida justificado** en Bash + Python stdlib (zero external deps, coste $0 de tokens).

### T-276 (Regla dura en `orchestrator`)
- Tarea puramente interna de gobernanza y contrato sobre `.agents/skills/orchestrator/SKILL.md` y `.agents/config/orchestration-playbooks.yaml`.

### T-277 (Benchmark E2E combo vs modelo directo)
- Tarea empírica ejecutada contra las pasarelas reales de la flota (`omniroute` y `freellmapi`) usando el ejecutor de T-275 y `opencode v2.5.1`.

### T-278 (Cierre E2E real en PR en borrador)
- Tarea de validación integral sobre una tarea real acotada del repositorio usando el defecto ganador de T-277.

## Investigación Técnica y Fuentes

### Evidencia interna verificada
- `.agents/config/model-inventory.yaml:1-7`: `generated_at: 2026-12-13T10:15:40`, `selector_total_visible: 71`, `free_models: 58`, 25 con `probe.status == tool_ok` (`omniroute`: 13/13, `freellmapi`: 12/21, `openrouter`: 0/11, `opencode`: 0/10, `unorouter`: 0/3).
- `.gitignore:120-122`: ignoraba `.agents/config/model-inventory.yaml` (retirado en T-274 bajo aprobación explícita del operador).
- `scripts/agent/worktree-dispatch.sh:43-52`: contrato `--task-id`, `--profile`, `--branch`, `--json`.
- `scripts/agent/verify-goal.sh:45-54`: contrato `--task-id`, `--fast`, `--allow-dirty`, `--json`.
- `.agents/config/orchestration-playbooks.yaml:4-72`: `direct_max_files: 3`, `plan-big-execute-small`, `review-gate`.
- `.agents/skills/orchestrator/SKILL.md:114-166`: umbral `<= 3`, circuit breaker 3 `FAIL` → `/gate`, Decision Gate antes de `/promote`.
