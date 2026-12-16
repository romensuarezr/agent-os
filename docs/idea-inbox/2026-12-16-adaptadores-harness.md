# Idea: Adaptadores de harness (arquitectura hexagonal)

> **Fecha**: 2026-12-16
> **Origen**: Operador, observando OpenCode como harness
> **Estado**: 💡 REGISTRADA, NO APROBADA

## Contexto y Motivación
Nuestro arnés lanza el harness como proceso externo, así que sus
herramientas nativas (subagentes, panel, sesiones) no aparecen ni
se aprovechan. El core debe definir el puerto de despacho
(contrato, caja, juez, registro) y cada harness (OpenCode,
Antigravity, Hermes) ser un adaptador que implementa ese puerto
con sus herramientas nativas cuando aporten, sin perder
compuertas ni agnosticismo. Detección del harness presente y
adaptador opcional; sin adaptador, la vía genérica sigue.

## Evaluación de Impacto
- **Complejidad estimada**: M
- **Riesgo**: Medio (acoplarse a un harness; mitigar con puerto
  único y adaptador opcional).
- **Acción requerida**: Si el operador aprueba en planning, se
  formaliza como tarea (encaja en T-294/T-297 o sprint propio).
