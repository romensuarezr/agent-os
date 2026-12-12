# Task-263: Validar harness E2E e inventario de objetivos (capa 0)

## Objetivo
Validar `scripts/ops/inference-e2e.sh` (rama PR #5) en dry-run, endurecer probes a `max_tokens` ≥256, corregir enmascarado de `base_url` y crear `.agents/config/inference-targets.yaml` sin secretos.

## Contexto técnico
- Harness y skill viven en `origin/docs/sprint-inferencia-e2e` (PR #5, borrador). Ejecución en worktree desde ese head; PR #5 **sin merge**.
- Parser YAML simple del harness: lista de mapas planos `provider/base_url/key_env/model/quota_*`.
- Defectos conocidos: probe texto `max_tokens:8`, tools `64`; `mask_url` conserva 1er/último octeto IPv4.

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 51 / 2026-12-11 — Régimen Desatendido.
- **Decisiones selladas**:
  - Reutilizar harness interno; sin librerías nuevas (justificado en `sprint-51-research.md`).
  - Probes con `max_tokens` ≥256 (configurable `--max-tokens`, defecto 256); tools también ≥256.
  - `mask_url` sin octetos reales: marcadores (`***`).
  - YAML sin valores de claves: solo `key_env` por nombre.
  - Un modelo candidato por proveedor: preferido o gratuito principal (regla para T-264).

## Caja de archivos
- `scripts/ops/inference-e2e.sh` (en worktree PR #5)
- `.agents/config/inference-targets.yaml` (nuevo; se promueve a la rama PR #5)
- `docs/sprints/sprint-51.md` (evidencia T-263)

## Criterios de done
- [ ] `--dry-run` OK contra YAML real; redacción verificada (ningún valor de entorno secreto en salida).
- [ ] `--max-tokens` ≥256 aplicado a probe texto y tools; enmascarado sin IPs parciales.
- [ ] YAML parseado por el harness sin dependencias YAML; modelo candidato único por proveedor.
- [ ] Deliberación `deliberate-plan.sh` sin ESCALADO.

## Anomalías → abortar a humano
Auth 401/403 en pasarela de gestión, secreto en salida, desviación del diseño macro.

## Estado de aprobación y deliberación
- [ ] Deliberación técnica completada (`deliberate-plan.sh`) — Veredicto: `PENDIENTE`
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — 2026-12-11 (régimen desatendido)
- Rama: worktree desde `origin/docs/sprint-inferencia-e2e`
