# Task-267: Capa 4 — Hermes/OpenCode contra combos, fallback Ollama e informe E2E

## Objetivo
Probar Hermes/OpenCode contra combos verificados; probar `ollama/qwen2.5:3b` con `--tools` y retirarlo del fallback de Hermes si no emite tool call válida; consolidar informe E2E y actualizar descripción del PR #5 (borrador, sin merge).

## Contexto técnico
- Hermes local: `~/.hermes/config.yaml`; fallback actual documentado: Gemini Flash → Flash Lite → FreeLLMAPI `auto` → Ollama (`docs/runbooks/omniroute-configuracion.md:181`, skill PR #5).
- OpenCode no se toca (solo verificación de conectividad/combo `auto/coding:free` dependiente de combos).
- Skill: `.agents/skills/inferencia-gratuita/SKILL.md` (rama PR #5).

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 51 / 2026-12-11 — Régimen Desatendido.
- **Decisiones selladas**:
  - Probar `ollama/qwen2.5:3b` con `--tools` (vía Ollama local). Si no hay `eco(valor=42)` válido: backup `~/.hermes/config.yaml` (timestamp, fuera de git), retirar entrada Ollama de la cadena de fallback, reiniciar/releer config según runbook y verificar Hermes responde.
  - Si sí emite tool call válida: **no retirarla**, documentar evidencia; aun así Ollama sigue fuera de combos de producción salvo decisión humana posterior.
  - Actualizar skill con datos reales (servido/latencias/cuota) y quitar «pendiente de primera corrida».
  - Informe E2E consolidado por capa con evidencia literal; reflejar resumen en descripción PR #5 vía `gh pr edit 5`, PR sigue **borrador, sin merge**.

## Caja de archivos
- `~/.hermes/config.yaml` (solo si falla probe; con backup previo)
- `.agents/skills/inferencia-gratuita/SKILL.md` (rama PR #5)
- `docs/sprints/sprint-51.md` (informe consolidado)
- Descripción PR #5 (GitHub)

## Criterios de done
- [ ] Hermes/OpenCode probados contra combos (resultado literal).
- [ ] `qwen2.5:3b` con `--tools`: veredicto con evidencia; retirada+backup+verificación solo si falla.
- [ ] Skill actualizada sin pendientes de primera corrida.
- [ ] Informe E2E consolidado por capa; PR #5 en borrador con descripción actualizada; deliberación sin ESCALADO.

## Anomalías → abortar a humano
Config Hermes no parsea tras cambio, backup imposible, Hermes no responde tras retirada, 429 con `retry-after`, cambio inesperado en producción.

## Estado de aprobación y deliberación
- [ ] Deliberación técnica completada — Veredicto: `PENDIENTE`
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — 2026-12-11
- Dependencias: T-265, T-266
