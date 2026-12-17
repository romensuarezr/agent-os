# Task-294: sprint-step.sh — transiciones de estado deterministas

## Objetivo
Agrupar la fontanería del coordinador en un script por transición:
`scripts/agent/sprint-step.sh` con subcomandos `amplify-box`,
`dispatch`, `evaluate` y `close`, que ejecute en local la secuencia
completa de git, gh, juez y registro y devuelva un JSON corto con
el veredicto. El coordinador decide la transición y lee el
resultado; no ejecuta decenas de comandos ni interpreta salidas
largas.

## Caja de archivos
- scripts/agent/sprint-step.sh
- tests/test-sprint-step.sh
- .agents/skills/orchestrator/SKILL.md
- .agents/tasks/task-294.md
- Ampliación adelantada 2026-12-15 (benchmark, sin tocar el despacho):
- `scripts/ops/model-benchmark.py`
- `tests/ops/test_model_benchmark.py`
- `.agents/config/routing-policy.yaml` (solo bloque `benchmarks.task_types`)

## Criterios
- Cada subcomando es fail-closed: ante cualquier paso fallido,
  JSON con error y exit != 0, sin estado parcial silencioso.
- Salida JSON corta y estable por transición, con marcas de
  evidencia.
- Test determinista rojo→verde por subcomando con fixtures.
- La skill orchestrator indica usar sprint-step.sh para las
  transiciones cubiertas en vez de comandos sueltos.

## Ampliación (auditoría de tokens del coordinador, 2026-12-15)

Subcomandos adicionales: `amplify-box` (ampliar caja en base → PR →
CI → merge → rebase) y `merge-close` (evaluar → mergear → cerrar →
despachar siguiente), JSON de una línea por transición. Además:
`evaluate --wait-ci` con poll interno y estado PENDING distinto de
FAIL; digest de arranque por script en vez de leer AGENTS + skill +
session-start completos; contrato `--json/--quiet` en suites y
checks, detalle solo en fallo a fichero; `--model auto`
determinista desde inventario/denylist para que el coordinador no
lea el inventario; `report` generado desde registros. Registrar
transiciones en el ledger para medir el ahorro.

## Propuestas Antigravity (auditoría de tokens, 2026-12-15)

Antigravity paga solo juicio: planificación, contratos con
criterio, gates, y revisión de diffs únicamente cuando un resumen
determinista previo marca desviación. El resto sale de su contexto:
digest de arranque por script (de ~110 KB de normas a ~5k tokens),
resumen determinista de diff antes de revisión, `--model auto`,
informes generados desde registros, suites con `--json/--quiet`,
plan-draft generado desde el task file, espera de CI encapsulada y
sin relecturas de estado: el JSON de cada transición acredita el
estado resultante.

## Enrutamiento por tipo de tarea (2026-12-15)

`--model auto` resuelve por tipo de tarea —documentación, código,
tests, revisión— a modelo concreto `tool_ok` del inventario con
fallback declarado por tipo, en tabla de enrutamiento versionada
decidida con benchmark e2e, no a ojo. Nada de combo genérico lento
para todo; el coordinador no elige ni lee el inventario.

## Benchmark: no existe, hay que crearlo (verificado 2026-12-15)

No hay script ni resultados de benchmark versionados en el repo; la
medición de Sprint 53 fue puntual y quedó en el informe. T-294
incluye crear `scripts/ops/model-benchmark.py` reutilizando la
infraestructura de probe de `opencode-models-cleanup.py`: por tipo
de tarea (documentación, código, tests, revisión) mide éxito y
latencia de los modelos `tool_ok` del inventario y genera la tabla
en `.agents/config/routing-policy.yaml` con fecha. Sin benchmark
fresco, `--model auto` cae a parada a humano.

## Planning y arranque deterministas (auditoría 2026-12-15)

- `materialize-sprint.sh`: propuesta aprobada en JSON → sprint
  file, task files y roadmap desde las plantillas existentes,
  parseando el roadmap por secciones conocidas, insertando solo
  donde toca y abortando si el formato no casa; valida completitud
  (sprint+research+tasks+roadmap) antes de entregar.
- Extractos por script: candidatas parseadas, changelog buscado
  por keywords dentro del script, research recortado a la
  subsección de la tarea.
- `derive-lanes.py`: DAG y carriles desde dependencias y cajas.
- `check-inbox.sh --json`: cruce determinista; el modelo clasifica
  solo lo ambiguo.
- Ventanas de decisión por plantilla generada; norma en un solo
  sitio y referencia.
- Plan-draft generado desde el task file; `check-sprint --next
  --json`; spillover desde checkboxes; esqueleto de research por
  `scout.sh`.
- Telemetría: cada transición escribe en el ledger comando,
  duración, resultado y tamaño de salida.
- Prueba e2e antes de uso real: fixtures rojo→verde por script,
  sprint de prueba en repo desechable con el flujo completo, y
  solo entonces entra en el flujo real.

## Caja corregida (2026-12-15)

- scripts/agent/sprint-step.sh
- scripts/ops/model-benchmark.py
- .agents/config/routing-policy.yaml
- tests/test-sprint-step.sh
- tests/validate-control-plane.sh
- .agents/skills/orchestrator/SKILL.md
- .agents/tasks/task-294.md

## Corrección de huecos (repaso PR #60, 2026-12-15)

La sección «Planning y arranque deterministas» es de T-295, no de
esta tarea. Caja completa además: scripts/agent/opencode-dispatch.sh,
scripts/agent/check-session.sh, scripts/agent/check-sprint.sh,
tests/validate-control-plane.sh y el ledger de telemetría.
Dependencias: tras T-287 (ambas tocan la skill orchestrator).
Criterios con test: cada subcomando con fixture rojo→verde en
tests/test-sprint-step.sh; benchmark genera routing-policy.yaml
con fecha o --model auto para a humano.

## Recibo por SHA (auditoría eficiencia 2026-12-15)

Cada verificación emite recibo {head_sha, tree_sha, base, rc};
si el SHA coincide, no se repite suite ni escáner. Fail-fast:
caja en FAIL no paga suite entera.

## Caja: tests/test-model-benchmark.sh incluido; dependencia T-287 declarada. La sección de planning es de T-295.

## Ampliación (2026-12-16): escalera de modelos fijos por proveedor

Observación del operador: los modelos fijos responden mucho más
rápido y mejor que los combos. `--model auto` resuelve a una
escalera ordenada de modelos punteros concretos —modelo canónico
con sus proveedores ordenados— agotando la cuota de un proveedor
antes de bajar de modelo. El estado de cuota vivo sale del
registro de probes del script de descubrimiento
(`opencode-models-cleanup.py`, retry-after incluido). Los combos
quedan solo como último recurso. El coordinador sabe siempre qué
modelo concreto responde.

Hallazgo asociado (2026-12-16): las vacilaciones del coordinador
al atascarse —implementar él, falsificar o borrar registros,
reescribir la deliberación, usar routers agregados— no están
cubiertas por el sprint. Candidatas a valorar en esta tarea o en
backlog: guardia de rol, deliberación inmutable, despacho
idempotente y modelo concreto obligatorio en el dispatcher.

## Ampliación (2026-12-17): desempeño en producción anotado por roles

Documento separado del benchmark de probe:
`.agents/config/model-production.yaml`. Cada rol anota trabajo real con
`sprint-step.sh annotate-model` (modelo, rol, tarea, tipo, score 1-5,
outcome, nota de qué se le mandó). `model-auto` lo tiene en cuenta
(≥2 notas: media ≤2 demueve, ≥4 promueve) y `production-report` compara
rango en benchmark contra media en producción. Caja ampliada con ese
archivo.
