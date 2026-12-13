# Sprint 53 — 2026-12-13 → 2026-12-18

## Estado
✅ Completado

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|---|---|---|---|
| T-274 | Inventario vivo y auditoría de exclusiones: incorporar `.agents/config/model-inventory.yaml` al PR en borrador (retirando de `.gitignore`), denylist `freellmapi/auto:solo-gratuitos`, auditoría de composición de `omniroute/auto/best-free` y `omniroute/auto/cheap`, actualización de `inferencia-gratuita` para regenerar con `opencode-models-cleanup.py --check --inventory-out` y gate de frescura `<7 días` | S | ✅ Hecho | — | `.agents/tasks/task-274.md` |
| T-275 | Ejecutor determinista OpenCode (`scripts/agent/opencode-dispatch.sh` + tests): lanza `opencode run -m <id>` en el worktree de `worktree-dispatch.sh`, allowlist dinámica desde `model-inventory.yaml` (`tool_ok` ≤7d y sin denylist), contrato de la task, timeout, captura literal, `verify-goal.sh --fast` como juez y bucle FAIL→reenvío literal (máx. 3 intentos, luego `/gate`) | M | ✅ Hecho | T-274 | `.agents/tasks/task-275.md` |
| T-276 | Regla dura de no-edición del coordinador + plantilla de informe de enrutamiento en `.agents/skills/orchestrator/SKILL.md` y `.agents/config/orchestration-playbooks.yaml` (umbral `<=3` `direct`, sin placeholders) | S | ✅ Hecho | T-274 | `.agents/tasks/task-276.md` |
| T-277 | Benchmark E2E combo vs modelo directo sobre la misma tarea real acotada: `omniroute/codigo`, `omniroute/auto/coding:free`, `freellmapi/auto:codigo` vs `freellmapi/command-a`, `freellmapi/gemini-flash-lite`, `freellmapi/codestral` (ctx 25600). Medir éxito, intentos, latencia, tool calls fallidas, modelo servido y cuota consumida; fijar defecto por dificultad | M | ✅ Hecho | T-275 | `.agents/tasks/task-277.md` |
| T-278 | Cierre E2E real en PR en borrador: delegar una tarea real completa a OpenCode con el defecto ganador de T-277, revisar diff como Antigravity (sin editar código de tarea), pasar `verify-goal.sh --fast` + informe de enrutamiento literal, abrir PR en borrador sin merge | S | ✅ Hecho | T-276, T-277 | `.agents/tasks/task-278.md` |

## Régimen Operativo del Sprint
- **Régimen**: Desatendida
- **Playbook obligatorio**: `plan-big-execute-small` + `review-gate` (`.agents/config/orchestration-playbooks.yaml`)
- **Regla dura**: El coordinador (Antigravity) NO edita código de tarea; solo planifica, instruye a OpenCode, revisa diffs y aplica compuertas.
- **Publicación**: Rama `feat/sprint-53-opencode-delegation` → PR en borrador. **Cero merges** (incluido el inventario) sin OK explícito del operador.
- **Orden de Carriles (DAG de dependencias)**:
  - Carril 1: `T-274 → T-275 → T-277 → T-278`
  - Carril 2: `T-276` (caja de archivos disjunta respecto a T-275/T-277)
- **Sellado en**: 2026-12-13 — Aprobación explícita del operador (`"A, aprobado, retira de .gitignore."`)

## Notas de planning
- **Spillover de `sprint-52`**: `T-268..T-272` constan `[APROBADO_EN_PLANNING]` en `docs/sprints/sprint-52.md`, aunque `T-268`, `T-269`, `T-271` y `T-272` tienen commits de cierre en `main` (`T-270` sigue pendiente). No se arrastran a Sprint 53 para preservar el foco.
- **Decisiones macro selladas**:
  1. Retirar `.agents/config/model-inventory.yaml` de `.gitignore:120-122` para incorporarlo en el PR en borrador.
  2. Excluir `freellmapi/auto:solo-gratuitos` aunque salga `tool_ok`.
  3. Auditar composición de `omniroute/auto/best-free` y `omniroute/auto/cheap`; excluirlas si no se demuestra 100% gratuito.
  4. Solo modelos con `probe.status == tool_ok` vigente (`<7 días`). Hoy: 25 de 58 gratuitos (`openrouter`, `opencode`, `unorouter` fuera).
  5. Circuit breaker estricto: 3 `FAIL` → `/gate` (human-in-the-loop).
  6. Cero secretos en Git.

## Evidencia de cierre (PR en borrador)

- **Commits literales**: `T-274` (`26321aa`), `T-276` (`a13c6a4`), `T-275` (`4d8061c`), `T-277` (`3a8bf26`).
- **Referencia**: `docs/sprints/sprint-53-e2e-benchmark.md`.
- **Defecto ganador por dificultad**:
  - Baja: `freellmapi/gemini-flash-lite` (3.491s)
  - Media/resiliencia: `freellmapi/auto:codigo` (21.814s) / `omniroute/auto/coding:free` (7.611s)
- **Nota**: Todo publicado en PR en borrador, cero merges realizados sin OK explícito del operador.
