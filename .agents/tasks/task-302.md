# Task-302: Solape install/sync (librería compartida)

## Objetivo
Extrae lógica común de install.sh y sync.sh (onboarding, denylist, configs) a librería copy-assets.sh con test e2e en repo desechable. Reutilizable en satélites.

## Caja de archivos
- scripts/agent/lib/copy-assets.sh
- scripts/agent/install.sh
- scripts/agent/sync.sh
- tests/test-install-sync.sh

## Criterios
- [ ] Librería compartida extraída de install.sh y sync.sh — test: `bash tests/test-install-sync.sh`
- [ ] Test e2e en repo desechable — test: `bash tests/test-install-sync.sh --e2e`

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 56 / 2026-12-18
- **Aprobado por**: Humano (Operador) — régimen Tarea a tarea (Clásico)
- **Decisiones e interfaces selladas**: librería copy-assets.sh extrae lógica común de install.sh y sync.sh (onboarding, denylist, configs); test e2e en repo desechable obligatorio; reutilizable en satélites; caja disjunta (carril 4, ejecutable en paralelo).
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Dependencias
—
