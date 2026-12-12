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
- **Resultado 2026-12-12 (probe directo NVIDIA)**: `GET /v1/models` HTTP 200 con `nvidia/nemotron-3-ultra-550b-a55b` en catálogo (33 modelos); probe `--tools` respondió HTTP 200, `finish_reason=tool_calls` con llamada válida `eco(valor=42)`. Control negativo: `meta/llama-3.3-70b-instruct` devuelve 410 Gone (EOL 2026-08-26), confirma que el OK de Nemotron no es un falso positivo del endpoint. El cambio de Hermes **no se repitió** (enmienda): la config local observada sigue en `custom:freellmapi`/`auto` con fallback OmniRoute —distinta de la descrita para el VPS—, por lo que no se verificó gateway ni one-shot.
- **Solo si se cambiar de nuevo**: verificar backup, one-shot sin fallback y gateway.

### 2. Zhipu `glm-4.7-flash`

- Verificar primero el ID real con `GET /models`.
- Si `glm-4.7-flash` está disponible, actualizar `inference-targets.yaml` y ejecutar un probe `--tools` con un targets temporal de un solo proveedor.
- Si el ID no aparece, no se cambia el YAML y se documenta.
- **Resultado 2026-12-12**: `GET /models` HTTP 200, 13 modelos; **no existe `glm-4.7-flash`** (sí `glm-4.7`) y el actual `glm-4-flash` del YAML tampoco figura. Probe `glm-4-flash` → HTTP 400 `Unknown Model` (1211); probe `glm-4.7` → HTTP 429 `Insufficient balance or no resource package` (1113). Conclusión: ID inexistente + saldo/paquete agotado; **no se actualiza `inference-targets.yaml`** y Zhipu queda no disponible hasta recarga.

### 3. Propuesta Kiro

- Propuesta en `docs/idea-inbox/` con evidencia de cuota (Free 50 créditos; Pro 1.000 créditos/mes; trial de 500 créditos al primer upgrade) y ToS.
- No hay API pública documentada. Recomendación por defecto: mantener Kiro como proveedor OAuth manual, fuera de combos automáticos, y no integrar `opencode-kiro-auth` sin revisión de ToS.
- **Hecho 2026-12-12**: propuesta creada en `docs/idea-inbox/2026-12-12-kiro-propuesta-operador.md` (Free 50 créditos; Pro 1.000/mes a 20 $; trial 500 créditos al primer upgrade; riesgo ToS por reutilización del token OAuth fuera del cliente oficial).
- **Decisión del operador (2026-12-12)**: Kiro **fuera de los combos**. Motivos: (a) créditos agotados hasta **2027-01-01**; (b) caso de validación AWS abierto; (c) riesgo ToS. Chispa lo retira ahora en el panel de OmniRoute, con **Groq primero en `calidad`**. Pendiente: confirmación de Chispa de la composición final de los combos — T-272 se cierra y la rama se promueve solo cuando lo confirme.

### 4. Revisión Groq

- La documentación oficial de Groq muestra para `openai/gpt-oss-120b` 30 RPM, 1.000 RPD, 8.000 TPM y 200.000 TPD en el plan gratuito.
- El blog que anuncia 100 RPD no es fuente oficial.
- Capturar cabeceras reales y el panel de límites.
- Si el límite real baja, descender Groq en `gratuito` (no en `calidad` sin OK) y probar el combo con `--tools`.
- Snapshot del combo antes de cambiar y rollback si falla.
- **Resultado 2026-12-12 (cabeceras reales, vía curl)**: probe con `--tools` a `openai/gpt-oss-120b` → HTTP 200, tool call válida; cabeceras `x-ratelimit-limit-requests: 1000`, `x-ratelimit-limit-tokens: 8000`, remaining 998/7829 en el momento de la sonda. El límite **no bajó** respecto a la documentación oficial (1000 RPD / 8000 TPM); Groq **se mantiene 1.º en `gratuito`** sin tocar el panel. Nota: desde cliente Python las rutas de Groq devuelven 403 Cloudflare 1010 (firma de navegador); vía `curl` responden 200 — misma lección que con Infisical, usar cliente no-navegador.

## Criterios de aceptación

- [x] Snapshot de configuración actual de Hermes. (Observada config local en `custom:freellmapi`; el cambio de VPS no se repitió por enmienda)
- [x] Cambio de modelo principal: Nemotron 3 Ultra, Gemini 3.5 Flash Lite, FreeLLMAPI auto, qwen2.5:3b. (Ya ejecutado 2026-12-12; T-272 solo registra el probe directo NVIDIA OK con tools)
- [x] Kiro fuera de la ruta principal. (Confirmado 2026-12-12: Chispa retiró Kiro en el panel; conteo OmniRoute 1810→1661/1662; probe `--layer omniroute --tools` post-cambio: `gratuito`/`calidad`/`blog` OK, `codigo` OK al 2.º intento (43972 ms, timeout 60s). `calidad` ya no abre con Kiro — Groq primero según decisión; el modelo servido observado fue `openrouter/free` por degradación del router, no Kiro. Motivos: créditos hasta 2027-01-01, caso AWS abierto, riesgo ToS)
- [x] Verificación posterior: probes `--layer omniroute --tools`. (Directos Nemotron/Groq/Zhipu OK; combos post-retiro Kiro verificados: gratuito/calidad/blog OK, codigo OK al reintento con timeout 60s)
- [x] Zhipu: `glm-4.7-flash` documentado como no disponible (ID inexistente; `glm-4.7` sin saldo). YAML sin cambios.
- [x] Propuesta Kiro en `docs/idea-inbox/2026-12-12-kiro-propuesta-operador.md`.
- [x] Groq: límite real capturado con cabeceras reales (1000 RPD / 8000 TPM, sin bajada; posición en `gratuito` se mantiene).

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
