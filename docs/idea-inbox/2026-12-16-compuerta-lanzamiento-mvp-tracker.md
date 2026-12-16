# Idea: Compuerta de lanzamiento desde el MVP tracker

> **Fecha**: 2026-12-16
> **Origen**: Operador
> **Estado**: 💡 REGISTRADA, NO APROBADA

## Contexto y Motivación
El cálculo del MVP tracker ya es determinista
(update-mvp-tracker.sh recalcula el % ponderado y
audit-mvp-tracker.sh contrasta criterios contra el código), pero
el % de cada capacidad lo pone un humano/agente y no hay
disparador al alcanzar el umbral: el tracker informa, no actúa.
Se propone: 1) mejorar el % de capacidad con evidencia
determinista (tests, criterios auditados) en vez de estimación,
y 2) una compuerta de lanzamiento: script que al cruzar el %
declarado dispare el mecanismo de lanzamiento (checklist de
funnel, publicación, captación) con parada a humano antes de
cualquier envío o cobro.

## Evaluación de Impacto
- **Complejidad estimada**: M
- **Riesgo**: Medio (disparar lanzamiento sin validación real;
  mitigar con parada a humano).
- **Acción requerida**: Si el operador aprueba en planning, se
  formaliza como tarea.
