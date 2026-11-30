# Sprint 47 — 2026-11-29 → 2026-12-06

## Estado
🟡 En curso

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|:---:|:---:|:---:|
| T-248 | Homologación y Actualización de Herramientas de Flota (Hermes `v0.23.5` e Infisical `v0.45.15`) | S | ✅ Hecho | — | [.agents/tasks/task-248.md](.agents/tasks/_archived/task-248.md) |
| T-249 | Generación Automática del Manifest de Assets en `close-sprint.sh` | M | ✅ Hecho | — | [.agents/tasks/task-249.md](.agents/tasks/_archived/task-249.md) |
| T-250 | Skill y Cliente CLI `bytebox-curator` para Gestión de Snippets y Knowledge Base | M | ✅ Hecho | — | [.agents/tasks/task-250.md](.agents/tasks/_archived/task-250.md) |
| T-251 | Endurecimiento y Verificación de Promoción a `main` (`promote-to-main.sh`) y Publicación Remota | S | ✅ Hecho | T-248, T-249, T-250 | [.agents/tasks/task-251.md](.agents/tasks/_archived/task-251.md) |

## Régimen Operativo del Sprint
> Sellado en arranque tras confirmación explícita del operador: A, aprobado (Régimen Desatendido).
- **Régimen**: Desatendida
- **Orden de Carriles (DAG de dependencias — Cajas de Archivos Disjuntas)**:
  - Carril 1 (Tooling & Flota): [T-248]
  - Carril 2 (Manifest Automático DX): [T-249]
  - Carril 3 (ByteBox Curator CLI & Skill): [T-250]
  - Carril 4 (Promoción & Convergencia): [T-251] (requiere T-248, T-249, T-250)
- **Sellado en**: 2026-11-29 17:34 UTC

## Notas de planning
- Estructurado en **3 carriles paralelizables de cajas disjuntas** (`T-248`, `T-249`, `T-250`) con concurrencia controlada `C=2` y 1 carril de convergencia/promoción final (`T-251`).
- Aborda las actualizaciones detectadas en la sonda determinista (`hermes` v0.23.5, `infisical` v0.45.15), automatiza el refresco del manifest de assets diferido desde el backlog, y dota a la flota de cliente soberano para ByteBox.
- Convergencia y certificación final en `promote-to-main.sh` para empaquetado seguro hacia `main`.
