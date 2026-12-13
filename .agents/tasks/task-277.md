# Task T-277 — Benchmark E2E combo vs modelo directo

## Estado
⬜ Pendiente

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 53 / 2026-12-13
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Ejecutar la misma tarea real acotada mediante `scripts/agent/opencode-dispatch.sh` (worktrees/ramas efímeras aisladas, limpiadas al medir) para los 6 destinos:
    - Combos: `omniroute/codigo`, `omniroute/auto/coding:free`, `freellmapi/auto:codigo`
    - Modelos directos `tool_ok`: `freellmapi/command-a`, `freellmapi/gemini-flash-lite`, `freellmapi/codestral` (contexto declarado 25600)
  - Medir y registrar literalmente en `docs/sprints/sprint-53-e2e-benchmark.md`:
    - éxito/fallo, intentos, latencia (s), tool calls fallidas, modelo realmente servido (si el gateway lo expone), cuota consumida (si hay cabecera / «sin señal» literal).
  - Decidir con datos el defecto por dificultad: combo para resiliencia, modelo concreto cuando importe latencia o capacidad específica.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
- `docs/sprints/sprint-53-e2e-benchmark.md`

## Criterios de aceptación
1. Los 6 destinos probados sobre la misma tarea real acotada con salidas literales (sin placeholders).
2. Tabla comparativa completa con todas las métricas pedidas.
3. Recomendación de defecto por dificultad fundamentada en los datos medidos.
