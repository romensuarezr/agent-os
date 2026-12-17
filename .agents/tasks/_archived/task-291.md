# Task-291: Escáner con redacción estricta e ignores justificados

## Objetivo

Eliminar la exposición de secretos en las salidas de error de `security-scan.sh` y
`validate-control-plane.sh`. Implementar redacción obligatoria, expandir la detección a
patrones genéricos sin exenciones laxas por prefijo, y estructurar el formato de
`.security-scan-ignore` con motivo y caducidad verificables.

## Contexto técnico

- Puntos ciegos C2 y C3 (CI/sync/seguridad) del Issue #52.
- `security-scan.sh` y `validate-control-plane.sh` imprimen el snippet del secreto en plano al detectar violaciones.
- Ignorados sin justificación; exención indiscriminada de `NEXT_PUBLIC_*` incluso para claves con sufijos como `SERVICE_ROLE_KEY`.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - Salida de escáneres filtrada obligatoriamente por `scripts/agent/lib/redact.sh`.
  - Detección de secretos sin importar prefijos públicos si el nombre contiene sufijos sensibles.
  - Formato de ignores exigido: `ruta:regla # justificación (expira: YYYY-MM-DD)`; ignores inválidos o expirados provocan fallo.
  - Fixtures de prueba dedicados en `tests/fixtures/security/` para validación rojo→verde.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/agent/security-scan.sh`
- `tests/validate-control-plane.sh`
- `tests/fixtures/security/`
- `tests/test-security-scan.sh`
- `.security-scan-ignore`
- `.agents/tasks/task-291.md`

## Dependencias

- **Dependencias**: T-290

## Criterios de done

- [ ] Snippets de secretos detectados aparecen redactados/enmascarados en consola.
- [ ] Variables de entorno sensibles son interceptadas incluso si llevan prefijo `NEXT_PUBLIC_`.
- [ ] Formato estructurado de `.security-scan-ignore` auditado deterministamente.
- [ ] Fixtures en `tests/fixtures/security/` demuestran bloqueo y redacción sin fugas.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`)
