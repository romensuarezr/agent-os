# Idea: Capa «declared» del orquestador inference-matrix

- **Fecha:** 2026-12-12
- **Origen:** Enmienda de alcance Sprint 52 (T-273).
- **Estado:** ✅ IMPLEMENTADA en T-273 (2026-12-14) — adaptador `scripts/ops/inference-matrix-declared.sh`, tests `tests/ops/inference-matrix-declared.sh` 16/16, referenciada en skill `inferencia-gratuita`. Sin `--apply` (solo `--check`/stubs).
- **Tipo:** Inferencia / Orquestación / Capa declarada de modelos.
- **Herramienta:** OpenCode (identidades de modelos en `~/.config/opencode/opencode.jsonc`).

## Contexto

El orquestador inference-matrix no tiene una capa «declared» que lea los modelos configurados por el usuario en `opencode.jsonc` y los valide empíricamente con probes de texto y `--tools echo(valor=42)` x3 secuenciales con pausa entre modelos.

## QUÉ (tareas para el planning, no el cómo)

1. **Crear adaptador** `scripts/ops/inference-matrix-declared.sh` (subcomandos: `declared`, `probe`, `report`; ninguno ejecutado por defecto).
2. **Leer modelos** de `~/.config/opencode/opencode.jsonc` (solo nombres e IDs de modelos, **nunca claves**).
3. **Probar cada modelo:** probe de texto + `--tools echo(valor=42)` x3 secuencial con pausa entre modelos.
4. **Clasificar resultados:** `ok`, `cooldown`, `429`, `error`, `no-tool-call`.
5. **Salida:** JSON estructurado + tabla Markdown legible. Cero secretos en salida.

## Criterios de aceptación

- [x] Lee únicamente nombres e IDs de modelos (no claves ni secretos).
- [x] Probe de texto + `--tools echo(valor=42)` x3 secuencial con pausa.
- [x] Clasificación: `ok`, `cooldown`, `429`, `error`, `no-tool-call`.
- [x] Salida JSON + tabla Markdown.
- [x] Cero secretos en salida.
- [x] Probado con `--check` y stubs; ningún `--apply` contra servicios reales.
