# Sprint 51 — Verificación E2E de la pila de inferencia gratuita

## Estado
🟡 En curso

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|---|---|---|
| T-263 | Validar el harness E2E (`inference-e2e.sh`) en dry-run, ajustar probes a `max_tokens` ≥256 y crear `.agents/config/inference-targets.yaml` con proveedores, `base_url`, `key_env`, modelo candidato y cuota declarada, sin secretos. | M | ⬜ Pendiente | — | `.agents/tasks/task-263.md` |
| T-264 | Corrida capa 1: APIs directas con `--tools`, modelo servido, latencia, tool calling y cuota/renovación o «sin señal»; clasificar proveedores y probar Ollama local modelo a modelo. | L | ⬜ Pendiente | T-263 | `.agents/tasks/task-264.md` |
| T-265 | Capa 2: FreeLLMAPI `/v1/models`, probe `auto` y búsqueda, diff contra capa 1 y YAML; corregir inventario y runbook; fijar `FREELLMAPI_SEARCH_URL`. | M | ⬜ Pendiente | T-264 | `.agents/tasks/task-265.md` |
| T-266 | Capa 3: verificar por API que los combos de producción (`gratuito`, `calidad`, `blog`, `codigo` y cualquier otro) no contienen Ollama; probes `--tools`, modelo servido, latencia y fallback forzado; corregir runbook. Solo si apareciera Ollama: snapshot, retirada, verificación y rollback. | M | ⬜ Pendiente | T-264 | `.agents/tasks/task-266.md` |
| T-267 | Capa 4: Hermes/OpenCode contra combos; probar `ollama/qwen2.5:3b` con `--tools` y retirarlo del fallback de Hermes si no emite tool call válida (backup previo); actualizar skill y consolidar informe E2E. | M | ⬜ Pendiente | T-265, T-266 | `.agents/tasks/task-267.md` |

## Régimen Operativo del Sprint
> Sellado en planning (2026-12-11) tras consulta proactiva única al operador; aprobación macro registrada en los task files T-263..T-267.
- **Régimen**: Desatendida (Nivel Macro sellado en planning + deliberación determinista nivel micro; avance sin parar entre tareas en camino limpio)
- **Orden de Carriles (DAG de dependencias)**:
  - Carril 1 (base y capa directa): T-263 → T-264
  - Carril 2 (FreeLLMAPI, tras T-264): T-265
  - Carril 3 (OmniRoute, tras T-264): T-266
  - Convergencia: T-267 (requiere T-265 y T-266)
- **Sellado en**: 2026-12-11 (operador: «Plan correcto. Régimen desatendido aprobado», con 3 enmiendas: 1 modelo/proveedor en T-264 salvo Ollama modelo a modelo; fallback T-266 definido antes de ejecutar con reversión garantizada; rama desde head PR #5, PR siempre en borrador sin merge y descripción actualizada al cierre)
- **Abortar a humano ante**: auth de gestión inválida, snapshot alterado, cambio inesperado en producción, limpieza del combo efímero fallida, 429 con `retry-after`.

## Notas de planning

- **Brief de referencia**: `docs/sprints/sprint-inferencia-e2e.md`, `scripts/ops/inference-e2e.sh`
  y `.agents/skills/inferencia-gratuita/SKILL.md` viven en el PR #5, que sigue **abierto y no
  mergeado**. El sprint los usa como punto de partida y no mergea el PR #5. **Rama de ejecución
  propuesta**: worktree desde `origin/docs/sprint-inferencia-e2e` (head del PR #5) para reutilizar
  el harness y la skill sin duplicarlos; el PR #5 se actualiza en borrador con los resultados.
  Si el operador prefiere una rama limpia desde `main`, se enmienda en la ventana de aprobación.
- **Fuente de verdad**: los probes reales contra las pasarelas, no los paneles ni los catálogos.
  Cada dato del informe lleva fecha, modelo servido, latencia y cuota/renovación o «sin señal».
- **Tool calling**: solo cuenta una llamada válida con argumentos correctos
  (`eco(valor=42)`). Una respuesta de texto no acredita tool calling.
- **Ollama local**: queda fuera de combos y fallbacks de agentes hasta que un modelo concreto
  demuestre tool calling. Válido solo para texto sin herramientas y embeddings.
- **Estado de partida de Ollama en combos**: `mistral-nemo:12b` ya fue retirado hoy de `gratuito`,
  `calidad` y `blog`, y los tres combos se probaron OK después. T-266 no repite esa retirada:
  verifica por API que ningún combo de producción contiene Ollama y solo aplica snapshot +
  retirada + verificación + rollback si reaparece. El runbook de OmniRoute aún menciona
  `mistral-nemo:12b` en varios combos; T-266 debe corregirlo si la API confirma que ya no está.
- **Límites**: probes mínimos, secuenciales y sin modelos de pago; claves solo por nombre desde
  Infisical `/shared`; cero secretos en archivos, informes, commits o chat; no se mergea nada.
- **Tooling updates (Paso 1c)**: la sonda detectó Hermes `1.0.0 → 1.0.2`, Infisical
  `0.45.14 → 0.45.21` y Glances `4.5.9 → 5.0.0`. Se dejan como **backlog** para no mezclar
  homologación de paquetes con una verificación de inferencia sensible a cuota; el operador
  puede enmendarlo. Las ideas de OpenCode `2.4.3` y Orca `1.4.283` están obsoletas (instaladas
  `2.5.1` y `1.4.305`) y se archivarán como superadas.
- **Higiene de roadmap**: el bloque «En curso» apunta al Sprint 48, ya archivado con todas sus
  tareas ✅ Hecho. En la materialización se sanea ese estado y se registran las tareas del
  sprint 51; no se cambia el estado de tareas históricas sin evidencia.
