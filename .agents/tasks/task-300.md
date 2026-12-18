# Task-300: Adaptadores de harness (arquitectura hexagonal)

## Objetivo
Patrón hexagonal: puerto único en core + adaptadores opcionales por harness (OpenCode, Antigravity, Hermes). Aprovecha herramientas nativas (subagentes, panel, sesiones) sin romper agnosticismo.

## Caja de archivos
- scripts/agent/lib/harness-port.sh
- tests/test-harness-adapter.sh

## Criterios
- [ ] Patrón hexagonal implementado con puertos y adaptadores — test: `bash tests/test-harness-adapter.sh`
- [ ] Agnosticismo preservado en documentación — test: `bash tests/test-harness-adapter.sh --docs`

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 56 / 2026-12-18
- **Aprobado por**: Humano (Operador) — régimen Tarea a tarea (Clásico)
- **Decisiones e interfaces selladas**: puerto único de despacho (contrato, caja, juez, registro) en scripts/agent/lib/harness-port.sh; cada harness (OpenCode, Antigravity, Hermes) implementa adaptador opcional con herramientas nativas (subagentes, panel, sesiones); sin adaptador, vía genérica; agnosticismo preservado.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Dependencias
—
