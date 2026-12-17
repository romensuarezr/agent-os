# Solape install/sync

- Fecha: 2026-12-17
- Origen: diagrama agent-os, cierre Sprint 55
- Estado: pendiente de triage

install.sh duplica lógica de copia de sync.sh (plantilla onboarding,
denylist, configs). Prueba de foco: tocar install antes del primer
despliegue a satélite es riesgo sin retorno inmediato. Versión mínima:
librería compartida de copia con test e2e en repo desechable.
