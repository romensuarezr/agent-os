# Task-265: Capa 2 — FreeLLMAPI unificado (`/v1/models`, `auto`, búsqueda)

## Objetivo
Probar FreeLLMAPI contra capa 1 y YAML: listado `/v1/models`, probe `auto` con `--tools`, endpoint de búsqueda; corregir inventario/runbook y fijar `FREELLMAPI_SEARCH_URL`.

## Contexto técnico
- Inventario `.agents/config/freellmapi-providers.yaml` (43 proveedores); entradas `<NOMBRE_EN_INFISICAL>` = nombre no verificado, no inventar.
- Harness `--layer freellmapi` ya sondea `auto` y búsqueda si `FREELLMAPI_SEARCH_URL` está definida.
- Scripts existentes: `scripts/ops/freellmapi-review.sh`.

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 51 / 2026-12-11 — Régimen Desatendido.
- **Decisiones selladas**:
  - Diff contra capa 1 (fuente de verdad) y contra YAML; discrepancia se documenta, no se maquilla.
  - Si la búsqueda no responde en endpoint deducido, se marca «sin verificar» y se anota endpoint real descubierto; no probar endpoints inventados en bucle.
  - Corregir `inference-targets.yaml` y runbook con fecha y evidencia literal.

## Caja de archivos
- `.agents/config/inference-targets.yaml`, `.agents/config/freellmapi-providers.yaml`
- `docs/runbooks/freellmapi-configuracion.md`
- `docs/sprints/sprint-51.md` (evidencia capa 2)

## Criterios de done
- [ ] `/v1/models`: conteo y diff vs capa 1/YAML escritos.
- [ ] `auto` probado con `--tools` (servido, latencia, cuota).
- [ ] Búsqueda: verificada o «sin verificar» con motivo; `FREELLMAPI_SEARCH_URL` fijada si se confirma.
- [ ] Cero secretos; deliberación sin ESCALADO.

## Anomalías → abortar a humano
401/403 en FreeLLMAPI, 429 con `retry-after`, cambio inesperado de catálogo que invalide capa 1.

## Estado de aprobación y deliberación
- [ ] Deliberación técnica completada — Veredicto: `PENDIENTE`
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — 2026-12-11
- Dependencia: T-264
