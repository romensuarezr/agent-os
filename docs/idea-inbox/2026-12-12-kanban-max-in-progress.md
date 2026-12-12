# Idea: Límite global de concurrencia del kanban de Hermes (`max_in_progress`)

- **Fecha:** 2026-12-12
- **Origen:** Revisión read-only del kanban de Hermes tras el endurecimiento de memoria del nodo de inferencia (swap 4 GiB + límites por contenedor).
- **Estado:** ✅ APLICADA (2026-12-12)
- **Tipo:** Tooling / Estabilidad de flota / Concurrencia.
- **Herramienta:** Hermes Agent 1.0.2, dispatcher embebido en el gateway (`kanban.dispatch_in_gateway: true`).

## Aplicación y evidencia (2026-12-12)

- **Copia previa:** `~/.hermes/config.yaml.bak-20261212T101540Z` (permisos `600`).
- **Bloque añadido** (líneas 1149-1150 del `config.yaml`):
  ```yaml
  kanban:
    max_in_progress: 4
  ```
- **YAML validado:** `max_in_progress: 4 int`.
- **Config efectiva:** `hermes config get kanban` → `max_in_progress: 4`.
- **Cap efectivo del dispatcher:** `configured: 4 effective: 4`.
- **Gateway:** `active`, MainPID `938` (sin reinicio).
- **Kanban:** `hermes kanban stats` → `running 0`.
- **Dry-run:** `hermes kanban dispatch --dry-run --json` → `spawned: []`, `memory_pressure: null`.
- **Rollback:** restaurar la copia indicada; el cambio es live en el siguiente tick.

## QUÉ (tareas para el planning, no el cómo)

1. **Fijar `kanban.max_in_progress: 4`** en `~/.hermes/config.yaml` del nodo de inferencia.
2. **Mantener `max_in_progress_per_profile` sin definir** mientras solo exista el perfil `default`; si se añaden perfiles, revisar y fijar un tope por perfil (propuesta inicial: 2) en una decisión separada.
3. **No tocar** `max_spawn`, `dispatch_interval_seconds` ni `failure_limit`.
4. **Aplicar solo con aprobación explícita del operador**, con copia previa de `config.yaml` (600) y sin reiniciar el gateway: el cap se relee en cada tick.
5. **Verificar** con `hermes config get kanban`, `hermes kanban dispatch --dry-run --json` y `hermes kanban stats`.
6. **Rollback** documentado: restaurar la copia o volver a dejar la clave sin definir; el cambio es live en el siguiente tick.

## Por qué (Justificación y Novedades Relevantes)

Hermes ya trae una protección de memoria, pero su valor derivado asume que Hermes es el único inquilino del host. Este nodo no lo es: comparte 24 GB con Ollama, Open-WebUI, Qdrant, OmniRoute, FreeLLMAPI y Glances. El 2026-12-11 hubo un evento de memoria casi agotada con swap a 0; fijar el cap explícito evita repetirlo.

### Hechos medidos (2026-12-12)

| Dato | Valor literal | Fuente |
|---|---|---|
| RAM total | `MemTotal: 24555836 kB` (23,42 GiB) | `/proc/meminfo` |
| Swap total | `SwapTotal: 4194300 kB` (4,00 GiB) | `/proc/meminfo` |
| vCPU | `4` | `nproc` |
| Límite Ollama | `memory=12 GiB`, `memory-swap=14 GiB` | `docker inspect` |
| Límite Open-WebUI | `memory=3 GiB`, `memory-swap=4 GiB` | `docker inspect` |
| Resto de contenedores (sin Ollama/WebUI) | `≈1,20 GiB` (OmniRoute 803,9 MiB + FreeLLMAPI 204 MiB + Glances 133,5 MiB + Qdrant 88,53 MiB + Ollama en reposo 141,3 MiB) | `docker stats --no-stream` |
| Servicio Hermes (cgroup) | `MemoryCurrent=832110592` B (793,5 MiB) | `systemctl --user show` |
| Baseline histórico del gateway | `rss_kib: 480928` (469,7 MiB) y `rss_kib: 361276` (352,8 MiB) | `~/.hermes/logs/gateway.log` |
| Evento casi-OOM | `mem_available_kib: 392864` (383,7 MiB), `swap_used_kib: 0`, `suspected_oom=True`, 2026-12-11T21:06Z | `~/.hermes/logs/gateway.log` |
| Unidad de cálculo por worker | `MEMORY_GUARD_MB_PER_WORKER = 512` (512 MiB) | `hermes_cli/kanban_db_dispatch.py:1670` |
| Default derivado por Hermes | `clamp(24555836/1024/512, 2, 8) = 8` | `derive_default_max_in_progress()` |

**Nota de honestidad:** durante la medición no había workers vivos (`hermes kanban stats`: `running 0`, board vacío), así que no se pudo muestrear un worker real. El consumo por worker se toma de la constante conservadora de Hermes (512 MiB), y el baseline del servicio sí es observado. Si se quiere una muestra directa de un worker, hace falta aprobar una tarjeta sintética en un board temporal; no se ha hecho para no ensuciar el board de producción.

### Cálculo del cap

Presupuesto en el peor caso (todos los topes a la vez):

```text
Ollama                 12,00 GiB
Open-WebUI              3,00 GiB
Resto de contenedores   1,20 GiB
Servicio Hermes         0,78 GiB
SO + Docker (reserva)   1,50 GiB
────────────────────────────────
Total                  18,48 GiB
Margen disponible       4,94 GiB  (23,42 - 18,48)
```

- **4 workers × 512 MiB = 2,00 GiB** → quedan **2,94 GiB** de margen, más los 4 GiB de swap como última red.
- **8 workers × 512 MiB = 4,00 GiB** → quedan **0,94 GiB**, por debajo del umbral `elevated` del propio guard (15 % de 23,42 GiB ≈ 3,51 GiB disponibles), que limitaría a 1 spawn por tick.
- **4 vCPU** → 4 workers es también el máximo razonable de paralelismo de CPU; los workers esperan APIs, pero las llamadas a Ollama local compiten por los mismos núcleos.
- **Decisión propuesta: `max_in_progress: 4`.**

El guard vivo de Hermes sigue aplicando por encima del cap: `critical` (<64 MiB o <5 % disponible) no spawnea nada y `elevated` (<128 MiB o <15 %) limita a 1 worker nuevo por tick. El cap de 4 es un techo, no una garantía de 4.

## Diseño de aplicación (ejecutado el 2026-12-12)

1. Copia de seguridad: `cp -p ~/.hermes/config.yaml ~/.hermes/config.yaml.bak-<UTC>` y `chmod 600` (realizada: `config.yaml.bak-20261212T101540Z`).
2. Edición YAML: `kanban.max_in_progress: 4` (sin tocar el resto de claves).
3. Sin reinicio: el dispatcher relee los caps en cada tick.
4. Verificación:
   - `hermes config get kanban` muestra `max_in_progress: 4`.
   - `hermes kanban dispatch --dry-run --json` devuelve `memory_pressure` ausente o `ok`.
   - `hermes kanban stats` sigue mostrando `running 0` con el board vacío.
5. Rollback: restaurar la copia o eliminar la clave (vuelve al derivado 8); live en el siguiente tick.

## Impacto Estimado

- **Riesgo:** bajo. Sin migración de datos ni reinicio de servicios.
- **Trade-off:** como máximo 4 tarjetas simultáneas; un swarm de más de 4 workers encola el resto hasta que haya hueco.
- **Ámbito:** un host (nodo de inferencia), todos los boards (el cap es host-level).
- **Coste de tokens:** $0; la revisión y el cálculo son deterministas.

## Hechos de entrada (verificados)

- `kanban.max_in_progress` está sin definir (`null`), por lo que Hermes aplica el derivado 8.
- El board `default` está vacío y sin workers (`stats`: todas las columnas a 0).
- El gateway lleva 12 h activo con 793,5 MiB de cgroup y sin swap usado.
- El evento casi-OOM del 2026-12-11 ocurrió antes del swap y de los límites por contenedor.
- **No se ha aplicado ningún cambio de configuración durante esta prospección.**

## Descartado con motivo / Fuera de alcance

- **Dejar `null` (derivado 8):** ignora los co-inquilinos y el casi-OOM previo.
- **Cap 8 o superior:** consume todo el margen y activa el throttle del guard.
- **Cap 1–2:** desaprovecha 4 vCPU y retrasa los swarms.
- **Tope por perfil ahora:** solo existe `default`; fijarlo serializaría el board.
- **Reiniciar el gateway:** innecesario; el cap se relee en cada tick.
- **Cambiar `max_spawn` o el intervalo de dispatch:** fuera del alcance de esta propuesta.
