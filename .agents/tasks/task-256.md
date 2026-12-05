# Task T-256: Handoff directo en régimen Desatendido

- **Estado**: PENDIENTE
- **Aprobación**: [APROBADO_EN_PLANNING]
- **Tamaño**: S
- **Dependencias**: —
- **Caja de archivos**: `.agents/workflows/sprint-planning.md`, `.agents/workflows/session-start.md`

## Objetivo
Eliminar la pausa manual (`"Listo para /session-start."`) al aprobar un sprint en régimen **Desatendida** dentro de `.agents/workflows/sprint-planning.md`, encadenando directamente con la Fase 1 de `.agents/workflows/session-start.md`.

## Criterios de aceptación
- Cuando el operador aprueba en régimen Desatendida (`A, aprobado`), `sprint-planning.md` sella el sprint, hace commit y continúa directamente con la ejecución de `session-start.md` sin esperar otro comando.
- Se mantienen intactas todas las aserciones de `tests/validate-control-plane.sh` (`searxng-client.sh --check`, `única autorización habilitante`, `Pausa asistida`).
