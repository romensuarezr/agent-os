# Task-240: Batería de Calibración de Paralelismo de Workers (Orca Worktrees `C=2` & Hydrogen)

## Objetivo
Ejecutar la batería de pruebas de calibración de concurrencia en Orca Worktrees (`C=2`) combinando la reactividad de `orca-reactive-wait.sh` y el nuevo backend Hydrogen para reevaluar la compuerta de paralelismo de workers (Gate T-140).

## Contexto técnico
En el Sprint 25, la compuerta de paralelismo arrojó un veredicto vinculante de `NO-GO` debido a la saturación de pasarelas de inferencia locales (P95 de 63.28s, 0% en Tier 1 < 10s). Con la llegada de Orca 1.4.268 (despertar reactivo sin polling) y la integración de modelos Hydrogen y cloud de baja latencia (T-238), es necesario realizar una prueba controlada bajo las métricas de Gate T-140 (`P95 < 45s`, `Max < 60s`, `Tier 1 >= 95%`, `0` procesos huérfanos) para determinar si es seguro levantar la restricción de modo puramente secuencial.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 45 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - Dependencia estricta de T-238 (Revisor Hydrogen completado).
  - Diseñar y ejecutar un script de calibración / benchmark controlado que lance 2 worktrees concurrentes en Orca (`C=2`) ejecutando tareas de prueba no destructivas.
  - Medir métricas de rendimiento: P50, P95, Latencia Máxima, tasa de Tier 1 y verificación de limpieza de recursos (cero huérfanos).
  - Registrar los resultados en un informe estructurado en `docs/architecture/concurrency-calibration-sprint45.md`.
  - Emitir veredicto formal (`GO` o `NO-GO`) para el levantamiento de la restricción de paralelismo en futuros sprints.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/benchmark-parallelism.sh` (o script de test de concurrencia en `tests/`)
- `docs/architecture/concurrency-calibration-sprint45.md` (o actualización de informe de arquitectura)
- `scripts/agent/worktree-dispatch.sh` (solo si se requieren ajustes menores en flags de concurrencia)

## Criterios de done
- [x] Batería de calibración `C=2` ejecutada de forma reproducible.
- [x] Métricas de latencia (P50, P95, Max) y Tier 1 cuantificadas con precisión.
- [x] Comprobación estricta de ausencia de procesos zombie o worktrees huérfanos tras la ejecución.
- [x] Documento de resultados y veredicto formal (`GO` / `NO-GO`) generado en `docs/architecture/`.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `CONSENSO` (Tier: agy / Modelo: gemini-4-hydrogen-medium)
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5) — Régimen Desatendido (Aprobado en planning: "A, aprobado")
- [x] APROBADO recibido — fecha/hora: 2026-11-29 11:38 UTC
- [x] Rama creada: multi-agent
- [x] Lock activo: no requerido en commit directo
- [x] Sesión cerrada correctamente
