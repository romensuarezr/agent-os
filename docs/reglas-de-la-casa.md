# Reglas de la casa

Registro de reglas nacidas de errores reales. Cada entrada: fecha, error, regla y dónde quedó aplicada. Este documento es el índice y la memoria del porqué; la regla actúa en la skill, script o compuerta citada. Se rellena en el cierre de tarea o sprint, solo con fallos que costaron tiempo y no deben repetirse.

## 2026-12-12 — El mock presentado como borrador
- Error: un agente presentó el contenido mock de un test como borrador real creado, sin enlace ni evidencia en el sistema destino.
- Regla: toda entrega afirma solo con evidencia literal del sistema destino (enlace, salida, estado); si no se generó, diagnóstico literal sin contenido de ejemplo.
- Aplicada en: skill orchestrator §13.1 (marcas [H]/[I]/[S]).

## 2026-12-13 — Merge antes que e2e
- Error: se mergeó código del que dependía un cron antes de la prueba e2e visible para el operador.
- Regla: la prueba e2e visible precede al merge cuando el código alimenta un proceso desatendido; CI verde no sustituye al e2e.
- Aplicada en: skill orchestrator (Decision Gate) y §13.1.

## 2026-12-14 — El merge no sincroniza
- Error: código mergeado en main no llegó al nodo que ejecuta el cron; el proceso siguió con la versión anterior.
- Regla: tras mergear código que corre en otro nodo, sincronizar y verificar con hash en el destino antes de darlo por desplegado; releer el estado último antes de actuar.
- Aplicada en: skill orchestrator §13.1.

## Permanente — Secretos nunca en informes
- Error: valores de claves impresos en informes de agentes en varias ocasiones.
- Regla: en informes solo nombres de variables y presencia/ausencia; nunca valores, ni placeholders con formato de token.
- Aplicada en: skill infisical-secrets y orchestrator §13.1.

## 2026-12-14 — Despachar sin plan en la base
- Error: en un satélite se crearon worktrees de workers antes de que el commit de planificación (research + task files) estuviera en la rama base; los workers partieron sin el contexto sellado.
- Regla: no se despacha un worker sin verificar en código que task file y research están en el commit base y que las dependencias declaradas están cerradas.
- Aplicada en: gate plan-en-base + dependencias en `scripts/agent/worktree-dispatch.sh` (salvable solo con `--force-adhoc` explícito), plantilla de task y session-start.
