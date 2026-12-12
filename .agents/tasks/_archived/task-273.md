# T-273 — Capa declared inference-matrix

> **Diseño macro aprobado en planning**  
> **[APROBADO_EN_PLANNING]**  
> **[IDEAS-INBOX] 2026-12-12**

## Contexto

Sprint 52 — Actualización determinista del stack. Tarea complementaria (depende de T-269).  
**Restricción**: Sin `--apply` contra servicios reales. Solo `--check` y stubs.

## Objetivo

Implementar capa «declared» del orquestador inference-matrix que lea los modelos declarados en `~/.config/opencode/opencode.jsonc` (solo nombres e IDs, nunca claves), probe de texto y `--tools echo(valor=42)` x3 secuencial con pausa entre modelos, clasificación ok/cooldown/429/error/no-tool-call y salida JSON + tabla Markdown.

## Condiciones de esta tarea

1. **Solo `--check` y stubs**: ningún `--apply` contra servicios reales.
2. **Token Coolify**: sale de Infisical vía `infisical run`; si no está, parar y reportar.
3. **Sin adaptador declarado**: checker propone en idea-inbox y no improvisa.
4. **Tests**: salidas literales de ejemplo; validación de formato JSON.
5. **Pausa para revisión**: antes de T-274.

## Desglose técnico

### 1. Adaptador inference-matrix-declared.sh

**CLI**: `scripts/ops/inference-matrix-declared.sh [--check] [--probe] [--report]`

**Subcomandos**:
- `declared` — Lee `~/.config/opencode/opencode.jsonc`, extrae solo nombres e IDs de modelos (grep/parseo, no claves).
- `probe` — Para cada modelo leído: probe de texto + `--tools echo(valor=42)` x3 secuencial con pausa configurable.
- `report` — Clasifica resultados: `ok`, `cooldown`, `429`, `error`, `no-tool-call`. Genera salida JSON y tabla Markdown.

### 2. Contrato `--check`

- **Solo lectura**.
- **Salida JSON** con: `current_model`, `probe_count`, `results[]`, `stateful`, `preconditions`, `update_available`, `risk`, `apply_allowed: false`, `message`.
- **Exit codes**: `0` (sonda completada), `20` (precondición bloqueante), `30` (error no precondición).

### 3. Precondiciones

- `~/.config/opencode/opencode.jsonc` existe y es legible.
- Extracción válida de nombres e IDs de modelos (solo campos públicos, sin claves).
- Herramienta `--tools` disponible y ejecutable.
- Pausa configurable entre probes (default 1s).

### 4. Post-verificación

- Salida JSON generada correctamente.
- Tabla Markdown formateada sin secretos.
- Clasificación en una de: `ok`, `cooldown`, `429`, `error`, `no-tool-call`.

### 5. Rollback

- Limpiar estado intermedio generado.
- Restaurar configuración previa.

### 6. Checker registry-driven

- `check-tooling-updates.sh` lee `tooling-registry.yaml`.
- Si no hay adaptador declarado → propone en idea-inbox.
- No se improvisa sin adaptador.

## Caja de archivos

- `scripts/ops/inference-matrix-declared.sh` — nuevo.
- `tests/ops/inference-matrix-declared.sh` — nuevo (stubs).
- `docs/idea-inbox/2026-12-12-inference-matrix-declared.md` — idea-inbox (no ejecutado).
- `.agents/tasks/task-273.md` — este archivo.

## Relación con otras tareas

- **T-268**: clasificación y registro completados.
- **T-269**: adaptadores deterministas por clase (principal).
- **T-270**: Infisical CLI + servidor (primer `--apply` real).
- **T-271**: FreeLLMAPI free-only y OmniRoute.
- **T-272**: Registro resultado Hermes + Zhipu + Kiro.

## Riesgos

- **OpenCode config**: `opencode.jsonc` puede contener referencias a proveedores con claves; el extractor debe filtrar solo nombres/e IDs explícitamente.
- **--tools availability**: `--tools` flag depende de la versión de OpenCode instalada.
- **Sin servicios reales**: usar stubs con salidas JSON literales de ejemplo.

## Insumos

- `.agents/config/tooling-registry.yaml`: entrada por herramienta (pending).
- `~/.config/opencode/opencode.jsonc`: archivo de configuración (leer solo).
- `scripts/agent/check-tooling-updates.sh`: patrón de checker.

## Notas

- Cero valores de secretos en la salida. Claves solo leídas y filtradas, nunca impresas.
- Token Coolify se resuelve en T-269 vía Infisical; si no está, reportar al operador.
- Sin `--apply` contra servicios reales en T-273.

## Evidencia (2026-12-14)

- Adaptador: `scripts/ops/inference-matrix-declared.sh` (`--check`/`--declared`/`--probe`/`--report`, defecto `--stub` sin red; `--no-stub` explícito). Contrato T-269 con `apply_allowed:false`, exit 0/20/30/64. Extrae solo proveedor/ID/nombre y `credential_declared` booleano; nunca imprime `apiKey` ni `baseURL`.
- Tests: `tests/ops/inference-matrix-declared.sh` — 16/16 ✅ (JSON válido, 5 clasificaciones literales, cero secretos, MD, exit 20/64, `--declared` real solo lectura).
- Referencia en skill: `.agents/skills/inferencia-gratuita/SKILL.md` § «Capa declared (T-273)». Idea-inbox actualizada a ✅.
- Sin `--apply` contra servicios reales (condición 1). Token Coolify no requerido: la capa declared no toca Coolify (patrón T-269 vía Infisical solo si aplica).

## Estado

**✅ Hecho** (T-273) — revisión del operador OK (2026-12-14); cierre formal con `close-task.sh`.
