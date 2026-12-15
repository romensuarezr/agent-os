# Task-282: `merge-conditional.sh` — las condiciones del Régimen A verificadas en código

## Objetivo

Cerrar el crítico 5 de la auditoría del PR #40: el merge condicional del Régimen
Desatendido A deja de ser solo prosa (§11.1) y pasa a verificarse con un script
determinista que devuelve PASS únicamente con evidencia comprobable de TODAS las
condiciones. Ausencia de evidencia = FAIL nombrando la condición.

## Contexto técnico

- Skill orchestrator §11.1: ocho condiciones con efecto práctico — CI verde; juez
  PASS que además afirma test del comportamiento cambiado; test en verde; diff en
  caja; sin secretos en el diff; sin envíos; sin contactos reales. Más la puerta
  nunca delegada: envíos/contactos reales exigen OK humano explícito.
- Hoy ningún script las verifica: `merge-conditional.sh` no existe.
- `verify-goal.sh` con T-280 aporta el veredicto de caja/test del comportamiento;
  GitHub (`gh`) aporta CI y estado del PR; `security-scan.sh` aporta la señal de
  secretos del diff.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 54 / 2026-12-15 («A, aprobado», Régimen A)
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Script nuevo `scripts/agent/merge-conditional.sh`, determinista, $0 tokens de
    inferencia, salida JSON + texto: `--task-id`, `--pr`, `--json`; exit 0 solo si
    TODAS las condiciones pasan.
  - Condiciones comprobables en código: (1) CI del PR verde vía `gh pr checks`;
    (2) juez `verify-goal.sh --strict` PASS sobre la rama del PR; (3) test que
    afirma el comportamiento cambiado presente en el diff y en verde; (4) diff
    dentro de la caja leída de la base; (5) `security-scan.sh` sin bloqueantes
    sobre el diff; (6) sin envíos: el diff no invoca comandos de envío/publicación
    (heurística determinista declarada y testeada); (7) sin contactos reales:
    el diff no introduce dominios/personas/datos fuera de la allowlist del contrato.
  - Cualquier condición no comprobable (sin `gh`, sin checks, sin evidencia) = FAIL
    fail-closed con la condición nombrada. Nunca PASS por ausencia de señal.
  - Emite el veredicto consumible por T-283 (`promote-to-main.sh`).
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/merge-conditional.sh` (nuevo)
- `tests/test-merge-conditional.sh` (nuevo)
- `tests/validate-control-plane.sh` (solo si registra la suite nueva)
- `AGENTS.md` (tabla CLI)
- `.agents/skills/orchestrator/SKILL.md` (§11.1: referencia al script como compuerta)
- `changelog.md`
- `.agents/tasks/task-282.md`

## Dependencias

- **Dependencias**: T-280

## Criterios de done

- [ ] Test rojo→verde por condición: cada ausencia (CI, juez, test, caja, secretos,
      envíos, contactos) produce FAIL exit ≠ 0 nombrando la condición.
- [ ] Test: PR simulado con todas las evidencias en verde → PASS exit 0.
- [ ] Test: sin `gh`/sin red → FAIL fail-closed, jamás PASS.
- [ ] Test: el test del comportamiento cambiado se exige presente, no solo juez PASS.
- [ ] `--json` con `status`, `conditions[]` con nombre y evidencia literal.
- [ ] `tests/validate-control-plane.sh` en verde; sin regresiones.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING — 2026-12-15, «A, aprobado»
- [ ] Deliberación técnica (`deliberate-plan.sh`) — la ejecuta el coordinador en el despacho
