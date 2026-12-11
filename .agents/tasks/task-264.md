# Task-264: Capa 1 — APIs directas (1 modelo/proveedor) + Ollama modelo a modelo

## Objetivo
Corrida capa 1 con `--tools`: modelo servido, latencia, tool calling válido y cuota/renovación o «sin señal» por objetivo del YAML de T-263.

## Contexto técnico
- Fuente de verdad del sprint: probes reales, no paneles/catálogos.
- Tool calling válido = `tool_calls[0]` con `eco` y `valor==42`. Texto ≠ éxito.
- Claves solo por nombre vía `infisical run --path=/shared`.

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 51 / 2026-12-11 — Régimen Desatendido.
- **Decisiones selladas (enmienda 1)**:
  - **Un solo modelo por proveedor** en primera corrida: el preferido/gratuito principal declarado en T-263.
  - **Excepción única**: Ollama local se prueba **modelo a modelo** (determinar qué modelo demuestra tool calling). Nunca proveedores remotos modelo a modelo.
  - Secuencial, mínimo, sin modelos de pago. `429` con `retry-after` detiene ese objetivo y se registra renovación.

## Caja de archivos
- `docs/sprints/sprint-51.md` (tabla evidencia capa 1)
- Informes generados en worktree (JSON crudo redactado, no commitear secretos)

## Criterios de done
- [ ] Cada proveedor remoto: 1 modelo, `--tools`, servido, latencia, estado tools, cuota o «sin señal».
- [ ] Ollama local: resultado por modelo (lista `/v1/models` local).
- [ ] Cero secretos en evidencia; deliberación sin ESCALADO.

## Anomalías → abortar a humano
`429` con `retry-after` (parar ese objetivo, escalar), 401/403 masivo inesperado, cambio en producción detectado.

## Estado de aprobación y deliberación
- [ ] Deliberación técnica completada — Veredicto: `PENDIENTE`
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — 2026-12-11
- Dependencia: T-263
