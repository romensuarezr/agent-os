# Sprint 48 — 2026-11-30 → 2026-12-07

## Estado
🟡 En curso

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|:---:|:---:|:---:|
| T-252 | Auditoría Determinista de Orquestación y Rendición de Cuentas en `orchestration-report.sh` y `close-sprint.sh` | M | ⬜ Pendiente | — | [.agents/tasks/task-252.md](.agents/tasks/task-252.md) |
| T-253 | Compuerta de Evaluación Pre-Merge de Diff (`deliberate-plan.sh --diff`) en Cierre de Tareas | M | ⬜ Pendiente | — | [.agents/tasks/task-253.md](.agents/tasks/task-253.md) |
| T-254 | Heurística y Rol Evaluador de Memoria Arquitectónica (ADR & Doc Advisor) | M | ⬜ Pendiente | T-252 | [.agents/tasks/task-254.md](.agents/tasks/task-254.md) |
| T-255 | Validación E2E del Flujo Completo con Workers OpenCode y Mini-Sprint Demo | M | ⬜ Pendiente | T-252, T-253, T-254 | [.agents/tasks/task-255.md](.agents/tasks/task-255.md) |

## Régimen Operativo del Sprint
> Se sella en la primera sesión de /session-start tras consulta proactiva única al operador.
- **Régimen**: [PENDIENTE_ARRANQUE — Desatendida | Tarea a tarea (Clásico)]
- **Orden de Carriles (DAG de dependencias — Cajas de Archivos Disjuntas)**:
  - Carril 1 (Rendición de Cuentas & Memoria Arquitectónica): [T-252 → T-254]
  - Carril 2 (Compuerta Pre-Merge de Diff): [T-253]
  - Carril 3 (Convergencia y Validación E2E con Workers OpenCode): [T-255] (requiere T-252, T-253, T-254)
- **Sellado en**: [PENDIENTE]

## Notas de planning
- Aborda directamente la necesidad de visibilidad y rendición de cuentas operativa exigida tras Sprint 47: desglose obligatorio de workers ejecutores vs evaluadores, modelos empleados, rondas de deliberación, veredicto de consenso vs enmiendas, y explicación determinista de ejecución secuencial vs paralela.
- Introduce la compuerta de evaluación pre-merge de diff en `close-task.sh` utilizando `deliberate-plan.sh --diff` para asegurar que el evaluador audite el código real antes de cualquier consolidación.
- Automatiza la heurística de evaluación de memoria arquitectónica para que el sistema sugiera formalizar ADRs en `docs/adrs/` ante cambios de topología, nuevos servicios soberanos o modificaciones estructurales.
- Corona el sprint con una prueba integral (T-255) mediante un mini-sprint demo ejecutado por workers de OpenCode y evaluado en plan y diff por nuestro juez, certificando el flujo completo.
- Automatiza la heurística de evaluación de memoria arquitectónica para que el sistema sugiera formalizar ADRs en `docs/adrs/` ante cambios de topología, nuevos servicios soberanos o modificaciones estructurales.
- Homologa las nuevas versiones upstream detectadas en la sonda matutina (OpenCode `v2.4.3` y Orca `v1.4.283`).
