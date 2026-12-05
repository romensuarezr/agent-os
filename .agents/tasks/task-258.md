# Task T-258: Validación de control plane

- **Estado**: PENDIENTE
- **Aprobación**: [APROBADO_EN_PLANNING]
- **Tamaño**: S
- **Dependencias**: T-256, T-257
- **Caja de archivos**: `tests/validate-control-plane.sh`

## Objetivo
Ejecutar la suite `bash tests/validate-control-plane.sh` tras los cambios de `T-256` y `T-257` para garantizar 0 regresiones en el control plane de `agent-os`.

## Criterios de aceptación
- `bash tests/validate-control-plane.sh` pasa al 100% sin errores ni regresiones.
