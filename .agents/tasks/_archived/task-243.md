# Task-243: Activación Operativa de Paralelismo Controlado (`C=2`) en Orquestación, Merge Multi-Carril y Sesión

## Objetivo
Materializar operativamente el dictamen vinculante **GO** de T-240 (`docs/architecture/concurrency-calibration-sprint45.md`) habilitando concurrencia controlada con tope `C=2`, soporte de merge multi-carril en `worktree-merge.sh` y guía de carriles paralelos en `.agents/workflows/session-start.md`.

## Contexto técnico
La calibración empírica T-240 con Hydrogen certificó `P95=9.93s < 45s`, `Tier 1=100%` y `0` huérfanos bajo `C=2`. Sin embargo, la prueba en vivo durante el planning de Sprint 46 mostró dos fricciones operativas a resolver para activar `C=2` en producción:
1. En `.agents/config/orchestration-playbooks.yaml` no existe un límite declarativo explícito (`max_concurrent_workers: 2`) ni control en `worktree-dispatch.sh` / `orca-orchestrate.sh` para serializar/degradar limpiamente si se supera el tope.
2. En `worktree-merge.sh`, tras integrar el primer carril paralelo en `fast-forward`, `HEAD` avanza en la rama destino y el segundo carril paralelo falla en `fast-forward` a menos que use `--strategy no-ff` o rebase controlado; además, `worktree-merge.sh` no resuelve automáticamente `worktree_path` desde `dispatched.jsonl` si se despachó con `--path` personalizado.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 46 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - `.agents/config/orchestration-playbooks.yaml`: declarar `max_concurrent_workers: 2` (y fallback a `1` ante saturación).
  - `scripts/agent/worktree-dispatch.sh`: añadir soporte `--max-concurrency <N>` (leyendo default de configuración o `2`), contabilizar worktrees activos y emitir aviso/bloqueo limpio si se alcanza el tope.
  - `scripts/agent/worktree-merge.sh`:
    - Si no se pasa `--path`, consultar `.agents/context/dispatched.jsonl` (o `--registry`) antes de asumir la ruta por defecto `<padre>/<repo>-<task-id>`.
    - Añadir soporte seguro multi-carril (ej. `--auto-strategy` o fallback controlado a `--no-ff` cuando `fast-forward` no aplica por avance limpio de `HEAD` en cajas disjuntas, abortando si hay conflictos de merge).
  - `scripts/agent/orca-orchestrate.sh`: alinear límite `C=2` en despacho paralelo con degradación automática a modo secuencial.
  - `.agents/workflows/session-start.md`: actualizar guía operativa para permitir ejecución paralela `C=2` de carriles con cajas disjuntas manteniendo la consolidación exclusiva del Coordinador.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/worktree-dispatch.sh`
- `scripts/agent/worktree-merge.sh`
- `scripts/agent/orca-orchestrate.sh`
- `.agents/config/orchestration-playbooks.yaml`
- `.agents/workflows/session-start.md`

## Skills
- `agent-os-scripts`
- `implementar-feature-dry`

## Criterios de done
- [x] `orchestration-playbooks.yaml` declara `max_concurrent_workers: 2` y políticas de fallback.
- [x] `worktree-dispatch.sh` implementa control de `--max-concurrency` sin romper compatibilidad actual.
- [x] `worktree-merge.sh` resuelve rutas desde registro y soporta integración secuencial de carriles paralelos disjuntos sin conflictos.
- [x] `orca-orchestrate.sh` y `.agents/workflows/session-start.md` actualizados con reglas de paralelismo `C=2`.
- [x] Scripts pasan sintaxis bash (`bash -n`), preservan `+x` y son compatibles Linux/macOS.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 13:33 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-243-parallelism-c2-multilane-merge
- [x] Lock activo: .agent-session.lock (T-243)
- [ ] Sesión cerrada correctamente
