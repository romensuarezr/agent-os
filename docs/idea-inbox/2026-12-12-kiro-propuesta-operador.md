# Idea: Kiro — propuesta de cuota/ToS y posición en combos (T-272)

- **Fecha:** 2026-12-12
- **Origen:** T-272 (Sprint 52, carril 2).
- **Decisión del operador (2026-12-12):** Kiro **fuera de los combos**; «Chispa» lo retira ahora en el panel de OmniRoute, con Groq primero en `calidad`. Cierre de T-272 condicionado a la confirmación de Chispa de la composición final.
- **Estado:** ✅ DECIDIDA por el operador (2026-12-12) — ejecución en el panel a cargo de Chispa; T-272 se cierra cuando confirme la composición final.
- **Tipo:** Inferencia / Proveedor OAuth / Cuota y términos.

## Contexto

Kiro está conectado por OAuth en OmniRoute (Sonnet/Haiku 4.5, GLM-5,
DeepSeek V3.2, Qwen3 Coder Next, GPT OSS 120B). El panel lo marca
descontinuado y fuera de combos automáticos, pero funciona. Hoy ocupa la
1.ª posición del combo `calidad` y aparece en `gratuito` (Sonnet 4.5),
`blog` (Haiku 4.5) y `codigo` (Qwen3 Coder Next), según
`docs/runbooks/omniroute-configuracion.md`.

## Motivos de la decisión (operador, 2026-12-12)

1. **Créditos agotados hasta 2027-01-01**: la cuota de Kiro no estará disponible hasta esa fecha, por lo que mantenerlo como 1.º en `calidad` dejaría el combo principal apoyado en un proveedor sin saldo.
2. **Caso de validación AWS abierto**: la identidad/cuenta asociada está en validación ante AWS, con resolución incierta.
3. **Riesgo ToS**: reutilizar el token OAuth fuera del cliente oficial puede acarrear suspensión de la cuenta; sin API pública que lo ampare, el riesgo no es asumible para la ruta principal.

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

## QUÉ (decidido — ejecución en panel por Chispa, no por esta propuesta)

1. **Retirar Kiro de los combos**: ninguna posición en `gratuito`,
   `calidad`, `blog` ni `codigo`; Groq GPT OSS 120B pasa a 1.º en
   `calidad` (tools-verificado y 1000 RPD confirmados en T-272).
2. **Mantener el proveedor OAuth visible pero inactivo** en combos;
   no integrarlo en otros clientes ni reutilizar su token sin revisión
   de ToS registrada.
3. **Reevaluar solo tras 2027-01-01** y con el caso AWS resuelto.

## Criterios de aceptación

- [x] Decisión registrada (operador, 2026-12-12): Kiro fuera de los combos; Groq 1.º en `calidad`.
- [ ] Chispa confirma la composición final de los combos tras el cambio en panel (incl. snapshot/rollback si aplicó).
- [ ] Probe `--layer omniroute --tools` en verde sobre los combos resultantes.
- [ ] Cero secretos en este documento.
