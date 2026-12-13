# Benchmark E2E — Sprint 53 (T-277): Combo vs Modelo Directo

> Fecha: 2026-12-13
> Arnés: `opencode v2.5.1` ejecutado vía `scripts/agent/opencode-dispatch.sh` (`--max-attempts 1 --timeout 120 --json`)
> Inventario: `.agents/config/model-inventory.yaml` (`generated_at: 2026-12-13T10:15:40`, 25 `tool_ok` vigentes, denylist `.agents/config/model-denylist.yaml` activa)
> Tarea real idéntica en worktrees Git aislados (`/tmp/sprint53-bench-sEQdg4`): crear `slug_util.py` con `slugify(text: str) -> str` (stdlib `re`, `unicodedata`, NFKD sin diacríticos, minúsculas, secuencias no alfanuméricas a `-`, trim `-`, `""` vacío).
> Juez determinista: 5 casos (`"Hola Mundo"`, `"  Agent   OS -- v1.0!  "`, `"Café & Té"`, `"foo___bar"`, `""`).

## Resultados literales

| Destino | Tipo | Contexto | Veredicto | Intentos | Latencia (`duration_s`) | `opencode_exit` | `judge_exit` | Tool calls fallidas | Modelo servido (señal CLI) | Cuota consumida | Salida literal del juez |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | --- | --- | --- |
| `freellmapi/gemini-flash-lite` | directo | `None` (decl. `104857` est.) | **PASS** | 1 | **3.491** | 0 | 0 | 0 | no expuesto (CLI muestra alias `build · gemini-flash-lite`) | sin señal en CLI | `PASS: 5/5 cases` |
| `freellmapi/command-a` | directo | `104857` | **PASS** | 1 | **6.835** | 0 | 0 | 0 | no expuesto (CLI muestra alias `build · command-a`) | sin señal en CLI | `PASS: 5/5 cases` |
| `omniroute/auto/coding:free` | combo | `1048576` | **PASS** | 1 | **7.611** | 0 | 0 | 0 | no expuesto (CLI muestra alias `build · auto/coding:free`) | sin señal en CLI | `PASS: 5/5 cases` |
| `freellmapi/auto:codigo` | combo | `209715` | **PASS** | 1 | **21.814** | 0 | 0 | 0 | no expuesto (CLI muestra alias `build · auto:codigo`) | sin señal en CLI | `PASS: 5/5 cases` |
| `omniroute/codigo` | combo | `128000` | **PASS** (archivo listo antes del timeout) | 1 | **120.053** | 124 | 0 | 0 | no expuesto (CLI muestra alias `build · codigo`) | sin señal en CLI | `PASS: 5/5 cases` |
| `freellmapi/codestral` | directo | `25600` | **FAIL** (`GATE_REQUIRED`) | 1 | **120.097** | 124 | 1 | 0 | no expuesto (CLI muestra alias `build · codestral`) | `3 keys are paused by provider free limits (~2h)` | `FAIL: slugify('  Agent   OS -- v1.0!  ') -> 'agent-os-v10', expected 'agent-os-v1-0'` |

Logs literales: `/tmp/sprint53-bench-sEQdg4/logs-<proveedor>_<modelo>/attempt-1.log` y `judge-1.log`.

## Evidencia complementaria observada durante T-275 y T-276
- **T-276 (2 archivos pequeños de docs/YAML)**: `freellmapi/command-a` completó en 2 intentos (`76s` + `35s`, 1 tool call `Edit` fallida recuperada).
- **T-275 (script Bash/Python + suite de 6 tests)**:
  - `omniroute/codigo` agotó `300s` en intentos 1 y 2 (`EXIT_CODE=124`), dejando sintaxis rota y Python incompleto (`etc...`).
  - `freellmapi/command-a` en intento 3 (`69s`) alucinó `<background-result exited="0">All tests passed</background-result>` en texto (el juez real falló Test 1); en intento 4a (`240s`, `EXIT_CODE=124`) se quedó sin failover ante `cohere/command-a-03-2025 key1: timeout` (60s) + `4 keys are paused by provider free limits`.
  - `freellmapi/auto:codigo` sí mantuvo failover y llevó T-275 hasta **`All tests passed`** (`EXIT_CODE=0`, `94s` en el último ajuste).

## Decisión de defecto por dificultad (basada en datos)

| Dificultad | Defecto elegido | Motivo empírico |
| --- | --- | --- |
| **Baja** (edición acotada, helper/test único, latencia crítica) | **`freellmapi/gemini-flash-lite`** (directo) | El más rápido del benchmark (**3.491s**, 5/5 PASS, 0 fallos de tools). Fallback inmediato: `freellmapi/command-a` (6.835s). |
| **Media / Resiliencia** (varios archivos o iteraciones donde un proveedor fijado puede agotar cuota) | **`omniroute/auto/coding:free`** (combo) o **`freellmapi/auto:codigo`** (combo) | `omniroute/auto/coding:free`: **7.611s**, 5/5 PASS, exit 0. `freellmapi/auto:codigo`: **21.814s**, 5/5 PASS y único combo que demostró resiliencia real en T-275 hasta pasar todos los tests. |
| **Evitar como defecto** | `freellmapi/codestral`, `omniroute/codigo` | `codestral`: `ctx` 25600, timeout 120s, 3 claves pausadas (~2h) y FAIL lógico (`'agent-os-v10'`). `omniroute/codigo`: timeout 120s en benchmark y 2× timeout 300s en T-275. |

## Nota de auditoría de composición (sin cambios respecto a T-274)
- `omniroute/auto/coding:free` está en `model-inventory.yaml` con `tool_ok` (`2026-12-12T21:59:13`), pero al ser un combo dinámico de OmniRoute no visible en `/api/combos` se recomienda usarlo con precaución mientras `hidePaidModels=False` en OmniRoute; **`freellmapi/auto:codigo`** y **`freellmapi/gemini-flash-lite`** son las opciones más limpias para tareas desatendidas.
