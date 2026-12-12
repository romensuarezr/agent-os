# T-272 — Cambio Hermes + Zhipu + Kiro + Groq

> **Diseño macro aprobado en planning**  
> **[APROBADO_EN_PLANNING]**  
> **[ENMIENDA REGISTRADA 2026-12-12]**

## Contexto

Sprint 52 — Actualización determinista del stack. Carril 2 (depende de T-271). Incluye enmienda T-272.

## Objetivo

Registro del resultado del cambio modelo principal de Hermes ya ejecutado y verificado el 2026-12-12 (Nemotron 3 Ultra principal, fallbacks Flash Lite → FreeLLMAPI auto → qwen2.5:3b, backup chmod 600). T-272 no repite el cambio: su alcance en Hermes se reduce a registrar el resultado de la prueba del Nemotron directo de NVIDIA y, solo si se cambia, verificar backup, one-shot sin fallback y gateway.

Además: Zhipu `glm-4.7-flash` con probe `--tools`; propuesta Kiro con cuota/ToS (Kiro sigue 1º en «calidad», decisión pendiente del operador); revisión de Groq en `gratuito` con backup del panel.

## Enmienda T-272 (aplicada)

- **Cambio modelo Hermes principal**: Ya ejecutado y verificado el 2026-12-12. Nemotron 3 Ultra principal; fallbacks Gemini 3.5 Flash Lite, FreeLLMAPI auto, qwen2.5:3b. Backup con `chmod 600`. **No se repite**.
- **Alcance de Hermes en T-272**: Registro del resultado de la prueba del Nemotron directo de NVIDIA. Solo si se cambia, verificar backup, one-shot sin fallback y salud del gateway.
- **Kiro**: Sigue primero en el combo «calidad». No consta fuera de combos automáticos. La decisión sobre Kiro sigue pendiente del operador.

## Desglose técnico

### 1. Registro resultado Nemotron (enmienda T-272, alcance reducido)

- Cambio Hermes ya ejecutado 2026-12-12 con Nemotron 3 Ultra principal.
- Fallbacks en orden: Gemini 3.5 Flash Lite, FreeLLMAPI auto, qwen2.5:3b.
- Backup previo: `~/.hermes/config.yaml.backup-20261212-104733` (chmod 600).
- One-shot real de Hermes respondiendo con el modelo principal **sin fallback** (verificado en logs).
- **T-272 acción**: Registrar resultado de prueba del Nemotron directo de NVIDIA en este task file.
- **Solo si se cambiar de nuevo**: verificar backup, one-shot sin fallback y gateway.

### 2. Zhipu `glm-4.7-flash`

- Verificar primero el ID real con `GET /models`.
- Si `glm-4.7-flash` está disponible, actualizar `inference-targets.yaml` y ejecutar un probe `--tools` con un targets temporal de un solo proveedor.
- Si el ID no aparece, no se cambia el YAML y se documenta.

### 3. Propuesta Kiro

- Propuesta en `docs/idea-inbox/` con evidencia de cuota (Free 50 créditos; Pro 1.000 créditos/mes; trial de 500 créditos al primer upgrade) y ToS.
- No hay API pública documentada. Recomendación por defecto: mantener Kiro como proveedor OAuth manual, fuera de combos automáticos, y no integrar `opencode-kiro-auth` sin revisión de ToS.

### 4. Revisión Groq

- La documentación oficial de Groq muestra para `openai/gpt-oss-120b` 30 RPM, 1.000 RPD, 8.000 TPM y 200.000 TPD en el plan gratuito.
- El blog que anuncia 100 RPD no es fuente oficial.
- Capturar cabeceras reales y el panel de límites.
- Si el límite real baja, descender Groq en `gratuito` (no en `calidad` sin OK) y probar el combo con `--tools`.
- Snapshot del combo antes de cambiar y rollback si falla.

## Criterios de aceptación

- [ ] Snapshot de configuración actual de Hermes.
- [ ] Cambio de modelo principal: Nemotron 3 Ultra, Gemini 3.5 Flash Lite, FreeLLMAPI auto, qwen2.5:3b.
- [ ] Kiro fuera de la ruta principal.
- [ ] Verificación posterior: probes `--layer omniroute --tools`.
- [ ] Zhipu: `glm-4.7-flash` verificado o documentado como no disponible.
- [ ] Propuesta Kiro en `docs/idea-inbox/`.
- [ ] Groq: límite real capturado con cabeceras y panel.

## Relación con otras tareas

- **T-271**: depende de FreeLLMAPI y OmniRoute actualizados.

## Riesgos

- **Cambio modelo Hermes**: snapshot previo obligatorio; rollback simple si falla.
- **Groq límite real**: si baja, descender en `gratuito`; snapshot del combo antes de cambiar.

## Insumos

- `.agents/skills/inferencia-gratuita/SKILL.md`: posiciones actuales de proveedores.
- `docs/runbooks/omniroute-configuracion.md`: Groq GPT OSS 120B es primero en `gratuito` y `calidad`; Kiro está conectado por OAuth, marcado descontinuado y fuera de combos automáticos, pero funciona.
- `.agents/config/inference-targets.yaml`: Zhipu usa `glm-4-flash` en `https://api.z.ai/api/paas/v4`.
- `scripts/ops/inference-e2e.sh` (`--tools`, `--max-tokens ≥256`, redacción).

## Notas

- Cero valores de secretos en la salida. Claves solo vía `infisical run` o `INFISICAL_TOKEN`.
- Kiro fuera de combos automáticos; mantenimiento manual vía OAuth.

## Estado

**En ejecución** (T-272)
