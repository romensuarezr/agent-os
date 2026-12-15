# Task-290: Runner Python con conteo de tests >0 e inventario único de suites

## Objetivo

Corregir la suite de CI en Python para erradicar el falso positivo de PASS vacuo.
Asegurar que cada archivo de prueba tenga ejecución real (`Ran N tests` con `N > 0`),
incorporando `unittest.main()` en archivos faltantes y unificando el runner de CI
para evitar listas desincronizadas.

## Contexto técnico

- Punto ciego C1 (CI/sync/seguridad) del Issue #52.
- `tests/ops/test_web_compliance_geo.py`: carece de punto de entrada `unittest.main()`, provocando salida exit 0 sin ejecutar tests.
- `.github/workflows/ci.yml`: invocación dispersa con listas dispares.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 55 (aprobado en planning 2026-12-15 por el operador)
- **Decisiones e interfaces selladas**:
  - Incorporar `if __name__ == '__main__': unittest.main()` en `test_web_compliance_geo.py`.
  - Crear un runner unificado `tests/run-all-python-tests.py` que descubra y ejecute suites validando que el número total de tests corridos sea estrictamente mayor a 0.
  - Sincronizar el workflow `.github/workflows/ci.yml` para consumir el runner unificado.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `.github/workflows/ci.yml`
- `tests/ops/test_web_compliance_geo.py`
- `tests/run-all-python-tests.py`
- `.agents/tasks/task-290.md`

## Dependencias

- **Dependencias**: — (primera tarea del Carril 2)

## Criterios de done

- [ ] `tests/ops/test_web_compliance_geo.py` ejecuta sus pruebas al ser invocado directamente.
- [ ] Runner `tests/run-all-python-tests.py` descubre suites y falla si algún test falla o si el conteo es 0.
- [ ] `.github/workflows/ci.yml` adaptado para ejecutar el runner unificado.
- [ ] Verificación local confirma la ejecución de todas las pruebas unitarias en Python.

## Estado de aprobación y deliberación

- [x] APROBADO_EN_PLANNING (Sprint 55, 2026-12-15)
- [ ] Deliberación técnica (`deliberate-plan.sh`)
