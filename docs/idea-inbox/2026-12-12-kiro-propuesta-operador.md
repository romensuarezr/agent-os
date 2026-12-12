# Idea: Kiro — propuesta de cuota/ToS y posición en combos (T-272)

- **Fecha:** 2026-12-12
- **Origen:** T-272 (Sprint 52, carril 2). Decisión pendiente del operador.
- **Estado:** 💡 REGISTRADA, NO APROBADA — propuesta, no ejecutada.
- **Tipo:** Inferencia / Proveedor OAuth / Cuota y términos.

## Contexto

Kiro está conectado por OAuth en OmniRoute (Sonnet/Haiku 4.5, GLM-5,
DeepSeek V3.2, Qwen3 Coder Next, GPT OSS 120B). El panel lo marca
descontinuado y fuera de combos automáticos, pero funciona. Hoy ocupa la
1.ª posición del combo `calidad` y aparece en `gratuito` (Sonnet 4.5),
`blog` (Haiku 4.5) y `codigo` (Qwen3 Coder Next), según
`docs/runbooks/omniroute-configuracion.md`.

No hay API pública documentada de Kiro para consumo programático de terceros.

## Evidencia de cuota (fuentes públicas, verificadas 2026-12-12)

| Plan | Créditos | Fuente |
|---|---|---|
| Free | 50 créditos | [Kiro Pricing](https://kiro.dev/pricing) |
| Pro (20 $/mes) | 1.000 créditos/mes | [Kiro Billing](https://kiro.dev/docs/billing/) |
| Trial al primer upgrade a Pro | 500 créditos de prueba (12 meses) + resto del mes en Pro sin coste | [Kiro Pricing](https://kiro.dev/pricing) |

Los créditos se consumen por tarea/modelo y se reinician mensualmente; el
coste por crédito varía según el modelo (los de contexto grande consumen
más). Con 50 créditos Free, un uso automatizado continuo agota la cuota
rápidamente; Pro (1.000/mes) es el primer peldaño viable para uso sostenido,
pero sigue siendo un presupuesto cerrado, no un «gratis ilimitado».

## Riesgo ToS

- Kiro es un IDE/CLI de pago por suscripción; sus términos reservan la
  suspensión de cuentas por uso no conforme. Integraciones no oficiales que
  reutilicen el token OAuth fuera del cliente oficial operan en zona gris:
  riesgo de suspensión sin aviso y de pérdida del acceso.
- Herramientas comunitarias de «auth» para reutilizar la suscripción en
  otros clientes (p. ej. `opencode-kiro-auth`) no deben integrarse sin
  revisión explícita de términos por parte del operador.
- No se encontró API pública documentada que ampare el consumo vía
  pasarela.

## QUÉ (propuesta, no el cómo)

1. **Mantener Kiro como proveedor OAuth manual**, visible en el panel,
   fuera de la ruta principal automática.
2. **Decisión del operador** sobre su 1.ª posición en `calidad`: si Kiro
   sale de la ruta principal, ese combo necesita un nuevo primer modelo
   verificado (p. ej. Groq GPT OSS 120B, ya tools-verificado) antes de
   tocar el panel, con snapshot previo y rollback.
3. **No integrar** `opencode-kiro-auth` ni reutilizar el token OAuth en
   otros clientes sin revisión de ToS registrada.
4. Si se contrata Pro, registrar fecha de caducidad de créditos/trial y
   revisar el consumo antes de renovar.

## Criterios de aceptación (cuando el operador decida)

- [ ] Decisión registrada sobre la posición de Kiro en `calidad`.
- [ ] Si sale: snapshot del combo, reorder con modelo verificado y probe
      `--layer omniroute --tools` en verde.
- [ ] Si se mantiene: cuota monitorizada (50/1.000 créditos) y riesgo ToS
      aceptado por escrito.
- [ ] Cero secretos en este documento.
