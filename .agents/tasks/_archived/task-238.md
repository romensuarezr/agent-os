# Task-238: Revisor Desatendido Adversarial con Hydrogen y Auditoría de Diffs Post-Implementación

## Objetivo
Configurar el Revisor Ejecutor de Agent OS con perfiles de Hydrogen (`gemini-4-hydrogen-medium`/`high`) y dotar a `deliberate-plan.sh` de capacidad de auditoría adversarial sobre `git diff` post-implementación para evitar aprobaciones superficiales ("rubber-stamping").

## Contexto técnico
El análisis de 104 ejecuciones previas de `deliberate-plan.sh` reveló una tasa de 100% de `CONSENSO` en primera ronda sin objeciones sustanciales, dado que el revisor solo examinaba planes sintéticos breves antes de escribir código. Al habilitar un revisor adversarial alimentado por Hydrogen y evaluar el diff real de la tarea contra la caja de archivos y los criterios de aceptación, el régimen desatendido adquiere una verdadera compuerta de calidad técnica.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 45 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - `routing-policy.yaml`: registrar Hydrogen (`gemini-4-hydrogen-medium`, fallback `gemini-4-hydrogen-high`) como perfil predeterminado para el rol `reviewer`.
  - `scripts/agent/deliberate-plan.sh`:
    - Incorporar soporte para `--diff` o modo de auditoría post-implementación que tome el diff generado (`git diff HEAD~1` o rango de tarea).
    - Soporte para invocar el revisor especificando modelo vía CLI (`--model <name>`) o resolución vía `routing-policy.yaml`.
    - Mantener fallback determinista offline `SIN_REVISOR` con timeout estricto de 5s para garantizar coste $0 y no bloquear en entornos sin inferencia.
  - El revisor debe validar explícitamente:
    1. Violaciones a la caja de archivos declarada en el task file.
    2. Modificación de centinelas de control o bypass de tests.
    3. Calidad técnica y ausencia de regresiones evidentes.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `.agents/config/routing-policy.yaml`
- `scripts/agent/deliberate-plan.sh`
- `scripts/agent/lib/deliberation-prompt.sh` (si aplica)
- `tests/test-deliberate-plan.sh` (o tests relevantes en `tests/`)
- `docs/architecture/deliberation-regime.md` (o doc técnica de revisión)

## Criterios de done
- [x] `routing-policy.yaml` actualizado con perfiles de Hydrogen asignados a revisión.
- [x] `deliberate-plan.sh` acepta `--diff` y realiza auditoría adversarial con salida parseable estándar (`CONSENSO`, `REVISADO_CON_CAMBIOS`, `ESCALADO_A_HUMANO`, `SIN_REVISOR`).
- [x] Soporte para selección de modelo `--model` en CLI con fallback a `routing-policy.yaml`.
- [x] Timeout de 5s y degradación limpia a `SIN_REVISOR` preservada.
- [x] Tests de `validate-control-plane.sh` pasan sin regresiones.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `SIN_REVISOR` (offline fallback verificado $0 tokens)
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 11:38 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: multi-agent
- [x] Lock activo: no
- [x] Sesión cerrada correctamente
