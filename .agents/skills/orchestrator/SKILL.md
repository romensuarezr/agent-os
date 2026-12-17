---
name: orchestrator
description: Skill de orquestación declarativa multi-agente con gramática de comandos agnósticos (/goal, /subgoal, /dispatch, /judge, /gate, /merge) y compatibilidad multiplataforma (Hermes, Orca ADE, CLI).
---

# Orchestrator — Skill de Orquestación Declarativa Multi-Agente

Esta skill proporciona la interfaz de comandos operativos y el motor declarativo para que el agente **Coordinator** descomponga, despache, evalúe y consolide lotes de trabajo ejecutados por agentes concurrentes en Git Worktrees efímeros, garantizando coste 0 de tokens en las compuertas duras y preservación estricta de disco (ADR 004).

## Cuándo usar
- Coordinar flujos multi-agente complejos que requieren división en submetas y DAG de dependencias.
- Despachar subagentes a Git Worktrees efímeros aislados (`/dispatch`) sin ensuciar el workspace principal.
- Invocar compuertas de validación independiente (`/judge`) o compuertas de decisión humana (`/gate`).
- Integrar ramas completadas y purgar inodos de worktrees de forma segura (`/merge` y `/promote`).

---

## 1. Gramática de Comandos Declarativos y Mapeo Determinista

La skill unifica la sintaxis de comandos agnósticos, traduciéndolos de forma unívoca a flags de los scripts CLI del core:

| Comando Declarativo | Función / Rol | Mapeo Determinista CLI (Bash a 0 tokens) |
|---|---|---|
| `/goal <título>` | Registra la meta de alto nivel con End State Contract | Instancia `templates/goals/goal.schema.md` en `.agents/goals/goal-<ID>.md` |
| `/subgoal <título> [perfil]` | Añade un nodo al DAG de tareas asignado a un perfil | Registra tarea en `.agents/tasks/task-<ID>.md` con allowlist y dependencias |
| `/dispatch <perfil> <task-id>` | Aprovisiona el worktree efímero e inyecta contexto | `bash scripts/agent/worktree-dispatch.sh --task-id <task-id> --profile <perfil> --json` |
| `/judge <task-id>` | Invoca la compuerta de validación independiente (Ralph Loop) | `bash scripts/agent/verify-goal.sh --task-id <task-id> --strict --json` |
| `/gate approve\|reject <task-id>` | Compuerta de decisión humana (Human-in-the-loop) | Registra veredicto en `.agents/tasks/task-<task-id>.md` y desbloquea el DAG |
| `/merge <task-id> [target]` | Valida, integra hacia la rama destino y purga inodos | `bash scripts/agent/worktree-merge.sh --task-id <task-id> --target <target> --json` |
| `/promote [source] [--target main] [--push]` | Promueve de forma determinista la rama a main y sincroniza con remoto | `bash scripts/agent/promote-to-main.sh --source <source> --target <target> [--push] --json` |

---

## 2. Nuevos Flags en opencode-dispatch.sh (Integración T-XXX)

### --context-file <ruta>
Permite inyectar contenido de un archivo de contexto previo al prompt enviado a OpenCode. Esto es útil para:
- Reutilizar el último modelo exitoso y su contexto previo sin reescribirlo
- Ampliar una tarea reutilizando información de ejecuciones pasadas
- Mantener consistencia entre ejecuciones repetidas de la misma tarea

**Uso**: `bash scripts/agent/opencode-dispatch.sh --task-id T-XXX --model provider/model --context-file .agents/context/last-success.md --dry-run`

El contenido de cada archivo `--context-file` se inyecta como bloque `## Contexto previo de ejecución` al inicio del prompt, antes del contenido del task file y las instrucciones. Múltiples `--context-file` pueden especificarse y se inyectan en orden.

### --force-adhoc
Reenvía el flag a `worktree-dispatch.sh`, omitiendo la guardia de sprint activo. Exige `--reason <motivo>` no vacío, que el wrapper reenvía para registrar el bypass en `bypass-ledger.jsonl`; sin motivo el despacho falla antes de validar el modelo. Usar solo cuando sea necesario y consciente de las implicaciones de fail-closed.

**Uso**: `bash scripts/agent/opencode-dispatch.sh --task-id T-XXX --model provider/model --instruction "<encargo>" --force-adhoc --reason "<motivo>"`

### Integración con /promote
Al cerrar el ciclo de vida de una tarea, `/promote` invocará automaticamente `close-task.sh` si existió el task file activo y no se pasó `--no-close`.

---

## 3. Compatibilidad Multiplataforma

La skill unificada de `/orchestrator` es agnóstica del runtime subyacente y se adapta a:

1. **Hermes Agent (NousResearch / chat front-door)**:
   - Mapeo nativo a slash-commands (`/goal`, `/subgoal`).
   - Envío de notificaciones a través de la pasarela de mensajería (WhatsApp/Telegram/Slack) solicitando `/gate approve`.
   - Conector Concierge (`hermes-concierge`): interlocutor bidireccional entre la pasarela de chat y el Coordinador Antigravity en VPS, con retransmisión de preguntas y failover automático ante cuotas Google Pro (`agy` -> `agy2`).
   - Soporte v0.23+ para `hermes gateway attach` en clientes locales, catálogo de plugins ampliado (16 MiB) y gestión de variables de entorno con alcance de sesión.
2. **Orca ADE (onorca.com / Desktop IDE)**:
   - Integración directa con los runners de tareas en worktrees efímeros (`<padre>/<repo>-<task-id>/`, hermano al checkout, fuera del árbol).
   - Sincronización con el bus de eventos de federación (`control-mail` y compuertas `pending_approval`).
   - Soporte v1.4.256+ para visualización de subagentes OpenCode en tarjetas desacopladas dedicadas, persistencia automática de borradores de tareas y ciclo de vida de VM workspaces (suspender/reanudar).
3. **Terminales CLI y ACP (Anthropic / Claude Code / OpenCode)**:
   - Ejecución sin interfaz gráfica vía scripts Bash estándar consumiendo salidas JSON estructuradas.
   - Compatibilidad OpenCode v2.2.7+ aprovechando `Exit code: N` en shell, comandos `read` con offset negativo para colas de logs y reconexión resiliente de MCPs remotos.

---

## 4. Flujo Operativo del Coordinador (Single-Pane of Glass)

El Coordinador opera mediante 4 momentos estandarizados:

```mermaid
sequenceDiagram
    autonumber
    actor Usuario
    participant C as Coordinator
    participant D as worktree-dispatch.sh
    participant W as Worker (Coder)
    participant J as QA Judge (verify-goal.sh)
    participant M as worktree-merge.sh

    Usuario->>C: /goal Desarrollar feature multi-módulo
    C->>C: Desglose en DAG de Subgoals
    Usuario->>C: Aprobación del Plan (Fase 3.5)
    C->>D: /dispatch coder T-001
    D-->>W: Aprovisiona <padre>/<repo>-T-001/ (rama feat/T-001-coder)
    W->>W: Implementación en allowlist
    W->>C: Entrega lista
    C->>J: /judge T-001
    J-->>C: status: PASS (verify-goal.sh exit 0)
    C->>M: /merge T-001
    M-->>C: Merge ff-only & purge <padre>/<repo>-T-001
    C->>Usuario: Informe consolidado (consolidated-digest.json)
```

---

## 5. Consolidación Desatendida (`consolidated-digest.json`)

Para evitar que el usuario supervise manualmente cada worktree, el orquestador mantiene el estado global del lote en `.agents/context/dag-state.json` y genera un digest compacto al finalizar todas las submetas:

```json
{
  "goal_id": "GOAL-2026-09-27-01",
  "status": "COMPLETED",
  "total_subgoals": 3,
  "completed": 3,
  "failed": 0,
  "escalated": 0,
  "worktrees_purged": true,
  "tasks": [
    {
      "task_id": "T-054",
      "profile": "coder",
      "branch": "feat/T-054-deterministic-goals-engine",
      "judge_verdict": "PASS",
      "merged_into": "multi-agent"
    }
  ]
}
```

---

## 6. Catálogo Declarativo de Playbooks y Política de Enrutamiento (T-285)

> **Política de delegación sellada (T-285, Sprint 55, APROBADO_EN_PLANNING 2026-12-15):**
> - La **vía canónica y única de delegación** es el arnés determinista
>   `scripts/agent/opencode-dispatch.sh` con un **modelo del inventario vivo**
>   (`.agents/config/model-inventory.yaml`, `tool_ok` ≤7d ∧ fuera de denylist).
> - **Prohibida** la delegación de tareas de sprint a **subagentes de sesión**
>   (subagentes en memoria de la sesión del coordinador).
> - El modo `direct` (mono-agente en la sesión del coordinador, ≤3 archivos)
>   **NUNCA es auto-aplicable por umbral**; exige **parada obligatoria al operador
>   humano** y **autorización explícita registrada en el task report**.
> - Si no hay modelo disponible con `tool_ok` ≤7d: **fail-closed** — parada
>   inmediata y escalado al operador, **sin fallback silencioso** ni a subagente
>   ni a `direct`.
> - Ver `.agents/tasks/task-285.md`.

### 6.1 Regla dura de no-edición del coordinador (plan-big-execute-small)
En flujos `plan-big-execute-small` delegados a OpenCode (`scripts/agent/opencode-dispatch.sh`), el coordinador (Antigravity) **no edita código de tarea**: solo planifica, redacta instrucciones/contratos, revisa diffs y ejecuta compuertas (`/judge`, `/gate`, `/merge`).

Al delegar con `opencode-dispatch.sh`, pasar explícitamente `--skill <nombre>` si aplica una skill (nunca asumir autodescubrimiento).

Se mantienen intactos:
- Circuit breaker de 3 `FAIL` → `/gate`
- Decision Gate antes de `/promote`

Plantilla obligatoria de **Informe de Enrutamiento por tarea**:

| task_id | modelo/combo | intentos | latencia_s | veredicto_juez | modelo_servido | cuota_preservada | log_literal |
| --- | --- | --- | --- | --- | --- | --- | --- |
Prohibido usar placeholders en el informe de enrutamiento; todos los valores y salidas deben ser literales.

**Rotación automática ante fallos upstream (`--auto-fallback`)**:

- Un timeout (`124`), `429`, `paused` o `empty_completion` **no cuenta** para el circuit breaker de 3 `FAIL` lógicos.
- Usar `scripts/agent/opencode-dispatch.sh --auto-fallback` para rotar automáticamente por los modelos `tool_ok` vigentes (fuera de denylist).
- Solo se escala a `/gate` tras 3 `FAIL` lógicos del juez o cuando se agotan todos los candidatos permitidos.

Antes de despachar tareas o crear worktrees, el Coordinador evalúa la estrategia óptima según `.agents/config/orchestration-playbooks.yaml`:

1. **Vía Canónica de Delegación (T-285)**:
   - Toda delegación de tareas de sprint **debe** ejecutarse vía `scripts/agent/opencode-dispatch.sh` seleccionando un modelo del inventario vivo (`.agents/config/model-inventory.yaml`) con `tool_ok` ≤7d y fuera de `denylist`.
   - Queda **estrictamente prohibido** usar subagentes de sesión (invocados vía `Task` tool o equivalente en la sesión del coordinador) como vía de ejecución de tareas de sprint. Los subagentes de sesión solo pueden usarse para consultas de solo lectura, búsqueda, análisis o investigación que no modifican el repo, y para operaciones de diagnóstico determinista (`check-*`, `audit-*`, `verify-goal.sh`, etc.).
   - El modo `direct` (mono-agente en la sesión del coordinador, allowlist ≤3 archivos) **ya no se activa por umbral de archivos**. Requiere parada explícita al operador humano, autorización explícita registrada en el task report, y sin estos elementos el coordinador debe abortar y escalar (fail-closed).
   - Si no existe ningún modelo con `tool_ok` ≤7d y fuera de denylist: **fail-closed** — parada inmediata y escalado al operador, sin fallback silencioso ni a subagente ni a `direct`.
2. **Estrategias Canónicas**:
   - `direct`: Tareas acotadas $\le 3$ archivos, fixes localizados y tests puntuales en la sesión local.
   - `scout-then-build`: Prospección previa de solo lectura a coste $0 con `scout.sh` / `searxng-client.sh` antes de diseñar el plan.
   - `plan-big-execute-small`: Modelo director de alta capacidad planifica y define contratos; workers económicos o locales ejecutan el código mecánico.
   - `parallel-worktrees`: Despacho concurrente de tareas independientes del DAG en worktrees aislados (`worktree-dispatch.sh`).
   - `review-gate`: Auditoría determinista desacoplada previa a integración con `deliberate-plan.sh` y `verify-goal.sh`.
3. **Descubrimiento Dinámico de Modelos y Cuotas**:
   - El orquestador **never asume modelos fijos o listas hardcodeadas**. Previo a delegar tareas, sondea dinámicamente las capacidades del entorno (ej. `swarm action: models` en Antigravity, pasarelas locales o proveedores en OpenCode).
   - **Matriz de Enrutamiento Dificultad × Cuota**:
     - **Baja dificultad (código mecánico/boilerplate/JSON/tests)**: Asigna dinámicamente el modelo de menor esfuerzo (`low effort`, `flash_lite`/`flash`) que cuente con mayor cuota disponible, preservando los modelos de razonamiento profundo.
     - **Media dificultad (rutas dinámicas/server actions/integraciones)**: Asigna modelo de esfuerzo equilibrado (`medium effort`).
     - **Alta dificultad (arquitectura/seguridad transversal/refactors complejos)**: Asigna modelo de razonamiento profundo (`high effort` / `thinking` / `pro` / `inherit`).
4. **Rendición de Cuentas Obligatoria (Informe de Enrutamiento)**:
   - Al consolidar lotes de trabajo o cerrar tareas delegadas, el Coordinador debe emitir en el informe consolidado una tabla de rendición de cuentas con: tarea, arnés utilizado, modelo/esfuerzo asignado, justificación técnica del enrutamiento y balance de cuota preservada.

---

## 7. Reglas Críticas de Seguridad y Concurrencia

1. **Aislamiento Estricto**: Ningún worker puede acceder o modificar archivos de otro worktree concurrentemente.
2. **Circuit Breaker Activo**: Si `/judge` reporta `FAIL` en 3 intentos sucesivos, el Coordinator **detiene el lote** y solicita intervención mediante `/gate`.
3. **Purga Inmediata (ADR 004)**: Todo comando `/merge` completado debe forzar la eliminación del worktree y el `git worktree prune` para no saturar almacenamiento.

---

## 8. Protocolo de Promoción a Main y Decision Gate (`/promote`)

El comando `/promote` consolida la rama de trabajo hacia `main` (o la rama principal configurada) de forma totalmente determinista mediante `scripts/agent/promote-to-main.sh`.

### 8.1 Salvaguardas Deterministas
1. **Working Tree Limpio**: Comprueba de forma preventiva que no existan modificaciones o archivos huérfanos sin confirmar.
2. **Resolución de Topología de Worktrees**: Si la rama `main` está en uso por otro worktree (ej. `<project-root>`), el script detecta automáticamente su ubicación mediante `git worktree list --porcelain`, valida su limpieza y ejecuta la consolidación `git -C <target_wt> merge --ff-only <source>` allí directamente, evitando colisiones de working tree.
3. **Ejecución Mandatoria de Pruebas**: Ejecuta la suite completa `tests/validate-control-plane.sh` antes de realizar cualquier cambio en las ramas.

### 8.2 Decision Gate Mandatorio (Human-in-the-loop)
El agente **nunca debe ejecutar `/promote` de manera silenciosa ni desatendida**. Antes de invocar el comando o script, está obligado a presentar un Decision Gate al usuario con la siguiente estructura:

> **Precedencia declarada §8.2 vs §11.1 (T-283):** §11.1 tiene precedencia SOLO para merges a `main` cubiertos por un veredicto PASS de `scripts/agent/merge-conditional.sh` dentro de un sprint con Régimen A sellado (autorización macro de planning). Fuera de ese camino —sin script, sin PASS, sin sprint en Régimen A— manda este §8.2: Decision Gate humano previo, sin excepción. `promote-to-main.sh` lo hace cumplir: promover a `main` sin `--decision-gate-approved` exige `--merge-conditional` con evidencia; `staging-gate` sigue exigiendo siempre `--decision-gate-approved`.

```markdown
### 🛑 Decision Gate: Autorización de Promoción a Main (/promote)

- **Rama Origen (Source)**: `multi-agent`
- **Rama Destino (Target)**: `main`
- **Commit SHA**: `6d058dc` — «docs(sprint): mark sprint-09-core as completed»
- **Estado de Pruebas**: ✅ Control Plane 100% verificado (10/10 checks)
- **Acción Remota (--push)**: true (sincronizar con GitHub origin/main)

Por favor, confirma con **APROBADO** para proceder a consolidar en main y sincronizar con el repositorio remoto.
```

Únicamente tras recibir la confirmación explícita del usuario, el orquestador invocará `bash scripts/agent/promote-to-main.sh`.

---

## 8.3 Perfiles de Integración por Satélite (Integración Perfil)

La promoción y merge utilizan perfiles de integración definidos en `.agents/config/satellites.yaml` bajo el bloque `integration:`. Cuatro perfiles están definidos y un quinto default (`pr-main`) se aplica cuando no hay bloque `integration` declarado.

### 8.3.1 Cuándo entra la integración en el flujo

El perfil de integración se aplica después de `verify-goal` y `review-gate`:

1. **`/judge` / `verify-goal.sh`** — Valida la calidad del worktree (tests, lint, type-check).
2. **`/gate` / `review-gate`** — Compuerta de decisión humana (opcional, según política).
3. **Perfil de integración** — Se resuelven `target_branch`, `merge` y `strategy` según el perfil declarado o el default `pr-main`.
4. **Ejecución del merge/promoción** — `worktree-merge.sh` o `promote-to-main.sh` usan los parámetros resolvidos.

### 8.3.2 Los 4 perfiles y perfil default

| Perfil | `target_branch` | `merge` | `strategy` | `gates` | Descripción |
|---|---|---|---|---|---|
| **direct** (default when `integration:` without `profile`) | `main` | `direct` | `ff-only` | `[verify-goal]` | Merge rápido sin PR, sin gates intermedios. Solo local, `ff-only` acotado y gate `verify-goal` en verde. |
| **pr-main** (default when no `integration` block) | `main` | `pr` | `squash` | `[ci, verify-goal, decision-gate]` | Pull request con CI, revisión y decisión. Flujo estándar. |
| **staging-gate** | `main` | `pr` | `squash` | `[ci, verify-goal, decision-gate]` | Dos pasos (`rama → staging → main`) con gate de decisión entre ellos. |
| **release** | `main` | `pr` | `merge-commit` | `[ci, verify-goal, decision-gate]` | Merge de unidad tipo sprint con release automatizado al final del sprint. |

**Perfil por defecto `pr-main`**: Cuando el satélite declara un bloque `integration:` sin especificar `profile`, o cuando no hay bloque `integration` en `satellites.yaml`, se resuelve automáticamente `pr-main`.

### 8.3.3 Criterio explícito: merge directo vs PR

| Situación | Comportamiento |
|---|---|
| **Perfil `direct`** | `merge: direct` → integración directa sin PR (`ff-only` estricto, solo local, gates en verde). |
| **Perfil `pr-main` / `staging-gate` / `release`** | `merge: pr` → se crea Pull Request. Si hay CI remota, revisión o auditoría, la ruta es PR. Sin flags explícitos. |
| **`--direct` flag explícito** | Gana al perfil: `merge: direct` aunque el perfil digite `pr`. Solo local, sin push remoto. |
| **`--merge-commit` flag explícito** | Gana al perfil: usa `--no-ff` en vez de `--ff-only` o `--squash`. |
| **`--strategy <modo>` flag explícito** | Gana al perfil: `ff-only`/`squash`/`merge-commit` impone el modo indicado. |
| **`worktree-merge.sh`** | Resuelve el perfil y usa `PROFILE_MERGE`/`PROFILE_STRATEGY` como base; flags `--direct`/`--pr`/`--strategy` siempre ganan. |
| **`promote-to-main.sh`** | Resuelve el perfil y usa `PROFILE_MERGE`/`PROFILE_STRATEGY` como base; flags `--direct`/`--ff-only`/`--squash`/`--strategy` siempre ganan. |
| **`ff-only` solo local, acotado y gates en verde** | Solo aplicable al perfil `direct` y cuando no hay CI remiga ni flags `--pr`/`--push`. |

### 8.3.4 Flujo `staging-gate` en 2 pasos

El perfil `staging-gate` obliga a dos promociones consecutivas:

1. **Primera promoción**: `rama → staging`
   - Se ejecuta `promote-to-main.sh --source <rama> --target staging` (o `worktree-merge.sh` con staging como target).
   - En `--dry-run` simula el merge y valida que verify-goal pasa.
   - Si el worktree está limpio y el source branch está sobre staging, el merge avanza fast-forward a staging.

2. **Decision Gate**: Después de la primera promoción, se requiere aprobación humana.
   - `promote-to-main.sh` con `--decision-gate-approved` (o `DECISION_GATE_APPROVED=1`).
   - `worktree-merge.sh` con `--decision-gate-approved` (o `DECISION_GATE_FLAG=true`).

3. **Segunda promoción**: `staging → main`
   - Se ejecuta `promote-to-main.sh --source staging --target main`.
   - **Sin `--decision-gate-approved`**: falla con error `"ERROR: staging-gate exige --decision-gate-approved..."` (fail-closed).
   - **Con `--decision-gate-approved`**: pasa el merge y continua hacia main.

4. **Resultado final**: la rama del worker acaba en `main` mediante `staging` como intermedio, con gates `ci`, `verify-goal` y `decision-gate` superados en ambos tramos.

---

## 9. Protocolo de Latidos Proactivos & Telemetría (/heartbeat)

Cuando se ejecutan tareas intensivas o lotes paralelos (`/dispatch` múltiple), el Coordinador debe activar el latido proactivo para evitar el silencio de radio:

### 9.1 Disparadores
- Procesos de larga duración (>3–5 minutos) en workers (ej. compilación masiva de rutas estáticas, suites E2E, docker builds).
- Superación de hitos técnicos intermedios por parte de algún worker.

### 9.2 Formato Canónico del Latido de Progreso
```markdown
### 💓 Diagnóstico en Vivo & Latido de Progreso (Heartbeat)

Ningún agente está bloqueado ni colgado. El tiempo transcurrido corresponde a la compilación y validación aislada en sus worktrees:

#### 1. Coder T-XXX (<Título Tarea>)
- **Entorno**: `<worktree-path>`
- **Estado**: Código finalizado / Ejecutando validación
- **Entregables listos**: `<lista de archivos modificados/creados>`
- **Siguiente paso**: `verify-goal.sh` / compilación

#### 2. Coder T-YYY (<Título Tarea>)
- **Entorno**: `<worktree-path>`
- **Estado**: En progreso / Tests superados
...
```

---

## 10. Desacoplamiento de Build en Worktrees (Fast Verification vs Full Static Merge)

Para maximizar el rendimiento y evitar la contención destructiva de I/O de disco y memoria cuando múltiples workers operan en paralelo en un mismo repositorio:

### 10.1 Rol del Worker (Fast Verification en Worktree)
- El worker en su worktree efímero debe evitar compilar el proyecto completo para producción (ej. `next build` generando 30+ rutas estáticas concurrentemente).
- Debe validar su submeta mediante verificación rápida: comprobación estricta de tipos (`tsc --noEmit` o `npm run type-check`), linters (`eslint`) y suite de tests unitarios/integración focalizados (`npm test`).
- Comando estándar del worker:
  ```bash
  bash scripts/agent/verify-goal.sh --task-id <ID> --fast --allow-dirty --json
  ```

### 10.2 Rol del Coordinador (Full Static Merge en Árbol Principal)
- La ejecución del build completo de producción (ej. `next build` exhaustivo) se desacopla del worker y se realiza **una sola vez** en el árbol principal durante la compuerta de consolidación `/merge` o promoción `/promote`.
- Esto reduce el tiempo total de ejecución de un lote paralelo de varias tareas en más de un 60%, garantizando simultáneamente la integridad de tipos en los workers y la validez del artefacto final de producción en `main`.

---

## 11. Cierre Automático Post-Merge

Después de ejecutar `/promote` o `/merge` con éxito, el orquestador cierra automáticamente la tarea associated si:

1. El task file `.agents/tasks/task-<ID>.md` existe en el repo destino
2. El task file no está archivado (no está en `.agents/tasks/_archived/`)
3. No se pasó `--no-close` o `--close-task` fue especificado

El cierre automático invoca `close-task.sh <ID>` para:
- Actualizar el enlace de la fila al archivar
- Generar el digest de diseño
- Archivar el sprint si corresponde
- Dejar el árbol limpio

Esto garantiza que el ciclo de vida completo (desarrollo → merge → promoción → cierre) se complete de forma atómica sin intervención manual del usuario para la mayoría de las tareas estándar.

### 11.1 Régimen Desatendido A — merge condicional

El coordinador puede mergear el PR de una tarea **sin OK caso a caso** solo si se cumplen **todas** estas condiciones:

- CI verde.
- Juez `PASS`, que además verifica que existe un test que afirma el comportamiento cambiado (no solo CI verde).
- Test del comportamiento cambiado presente y en verde.
- Diff dentro de la caja/allowlist declarada en el contrato de la tarea.
- Sin secretos en el diff.
- Sin envíos (correo, mensajes, publicaciones ni acciones con efecto externo).
- Sin contactos reales (ni personas, direcciones, dominios o datos de terceros reales fuera de la allowlist).

La autorización macro sellada en sprint planning cubre este merge condicional; no sustituye la verificación de ninguna condición. Cualquier desviación —condición no cumplida, no comprobable o evidencia insuficiente— obliga a **parar y escalar a humano (fail-closed)**, sin mergear ni encadenar la siguiente tarea.

Las siete condiciones se verifican en código con `scripts/agent/merge-conditional.sh --task-id <ID> --pr <N> --json` (T-282): devuelve PASS (exit 0) solo con evidencia comprobable de CI verde, juez PASS, test del comportamiento en el diff, caja desde la base, sin secretos, sin envíos y sin contactos reales; cualquier ausencia es FAIL nombrando la condición. Es la compuerta que consume `promote-to-main.sh` (T-283).

**Precedencia (T-283):** cuando este §11.1 se cumple con PASS del script, tiene precedencia sobre la prohibición desatendida de §8.2 para ese merge concreto a `main`, cubierto por la autorización macro. En cualquier otro caso manda §8.2 (Decision Gate humano). Las puertas nunca delegadas (envíos/contactos reales) quedan intactas en ambos regímenes.

Puertas nunca delegadas:

- **Envíos y contactos reales**: siempre requieren OK humano explícito y caso a caso, además de las condiciones anteriores.
- Cualquier acción irreversible o con efecto externo no declarada en la allowlist.

Tras el merge, el **cierre formal es obligatorio antes de despachar la siguiente tarea**:

```bash
bash scripts/agent/close-task.sh <ID>
```

`close-task.sh` marca ✅ en el sprint file y archiva el task file (gate de dependencias lee ese estado). No se despacha la siguiente tarea hasta completar el cierre. El commit/PR de cierre —limitado al acta del sprint y al task file/archivado— queda cubierto por la misma autorización condicional.

Informe por tarea al operador (ver §13.1): veredicto primero, enlace al PR, evidencia literal y marcas `[H]`/`[I]`/`[S]`; acta final consolidada al cerrar el sprint.

## 12. Flujo Bidireccional Satélite ↔ Core (Señales)

### 12.1 En Satélites (Proyectos Hijos)

Cuando el orquestador coordina trabajo en un proyecto satélite (no `agent-os`):

1. **Distinguir assets propios vs. reutilizables**:
   - Assets propios del proyecto que NO son reutilizables → registrar en `.agents/config/local-assets.txt`.
   - `close-task.sh` ignorará esos paths al detectar promocionables.

2. **Detectar mejoras en assets compartidos**:
   - `close-task.sh` en satélite revisa archivos tocados (`scripts/agent/*`, `.agents/rules/*`, `.agents/workflows/*`, `.agents/skills/*`).
   - Si detecta cambios promocionables, imprime aviso:
     ```
     🔔 Detectada mejora/bug en asset compartido o skill promocionable: <lista>. Ejecuta: bash scripts/agent/contribute.sh . <archivo> --<tipo> --signal
     ```
   - El orquestador debe guiar al worker/operador a ejecutar `contribute.sh --signal` para promover.

3. **Promoción con señal (fail-closed, $0 tokens)**:
   ```bash
   bash scripts/agent/contribute.sh . <archivo> --<tipo> --signal
   ```
   - Genera señal en `$AGENT_OS_PATH/docs/external-inbox/YYYY-MM-DD-contrib-<satelite>-<slug>.md`.
   - Escanea dominios/IPs/rutas `/home/`/secretos; bloquea si encuentra literales privados no redactables.
   - El core se mantiene 100% agnóstico.

4. **Preservar personalizaciones al sincronizar**:
   ```bash
   bash scripts/agent/sync.sh <proyecto> --skip-customized
   ```
   - Omite archivos personalizados localmente con aviso ⏭️ sin sobrescribirlos.
   - Fusiona skills locales + core en `skills-manifest.yaml` vía `generate-skills-manifest.sh --apply`.

### 12.2 En `agent-os` (Core)

Al iniciar sesión/planificar sprint en el core (Coordinator):

1. Revisar `docs/external-inbox/` con `check-inbox.sh`:
   ```bash
   bash scripts/agent/check-inbox.sh
   ```
2. Detectar señales `contrib-*` de satélites pendientes de integración.
3. Integrar señales verificando agnosticismo (sin IPs/dominios/rutas privadas, secretos).
4. Incluir señales `contrib-*` como fuente de tareas en sprint-planning.

---

## 13. Informes, relevos y reglas nacidas de errores

### 13.1 Formato de devolución e informe
Todo encargo a un worker incluye la plantilla `templates/workflows/informe-devolucion.md` (o su ruta exacta) junto a la allowlist y el contrato de la task. La rellena quien ejecuta al entregar; el qa-judge la usa para su veredicto y el coordinador para el informe consolidado al operador. Una sola plantilla, tres emisores.

- La primera línea es el veredicto: hecho, a medias o bloqueado. Las malas noticias van en las dos primeras líneas.
- Marcas obligatorias en cada afirmación relevante: `[H]` hecho comprobado (con fuente o salida literal), `[I]` inferencia, `[S]` sin comprobar. Lo no marcado se trata como `[S]`.
- Calidad revisa también el encargo, no solo el resultado, con tres niveles: BLOQUEANTE (no puede salir así), CAMBIAR ANTES DE ENVIAR, NOTA.
- Si una devolución se equivoca, la siguiente lo dice a la vista; nunca se corrige en silencio.
- Antes de un cambio que alguien verá (merge, sync, envío), releer el estado último —rama, PR, entorno— en vez de fiarse del de arranque.

### 13.2 Relevo al llenarse el contexto
Al acercarse al límite de contexto, el agente escribe un relevo con `templates/workflows/relevo.md`: quién eres y qué leer en orden, primera tarea, resultado, abierto con dueño y no rehacer. El sucesor arranca leyendo el relevo más reciente y dice cuál usó; tras un resumen automático, vuelve al relevo en vez de fiarse del resumen.

### 13.3 Reglas nacidas de errores
En el cierre de tarea o sprint, si un fallo costó tiempo y no debe repetirse, el coordinador lo registra en `docs/reglas-de-la-casa.md` con fecha, error, regla y dónde quedó aplicada (skill, script o compuerta). El registro es el índice y la memoria del porqué; la regla actúa donde quedó aplicada. Si puede convertirse en compuerta determinista, se convierte; si no, queda como instrucción en la skill correspondiente.

---

## 14. Releases en el flujo

Cerrar un sprint del core incluye publicar su GitHub Release: bump de versión en `changelog.md` (única fuente de verdad) y, tras el Decision Gate del operador y el merge a main, `bash scripts/agent/close-sprint.sh <sprint> --release` crea el tag `vX.Y.Z` con notas desde la sección del changelog. Sin `--release` no se publica nada; sin `gh` autenticado degrada fail-soft con el comando manual.

Los satélites se instalan y sincronizan desde tag de release, no desde `main` flotante: así cada satélite declara qué versión del core corre (`sync.sh` ya registra la versión origen) y volver atrás es cambiar de tag. El perfil de integración `release` de `promote-to-main.sh --release` es la misma pieza para promociones puntuales fuera del cierre de sprint.

## 15. Transiciones por sprint-step.sh (T-294)

Las transiciones cubiertas se ejecutan con `scripts/agent/sprint-step.sh`
(`model-auto`, `dispatch`, `evaluate`, `close`, `merge-close`,
`amplify-box`, `digest`, `report`,
`annotate-model`, `production-report`), no con comandos sueltos: cada una
valida rol y estado contra el ledger antes de ejecutar —si el coordinador
implementó código, tocó registros o reescribió la deliberación, aborta— y
devuelve un JSON de una línea con el detalle en fichero de log.
`--model auto` resuelve a la escalera de modelos fijos por proveedor desde
benchmark fresco + inventario `tool_ok` menos denylist; los routers
agregados se rechazan en dispatch. `evaluate --wait-ci` distingue PENDING
(exit 2) de FAIL y reutiliza recibo por SHA. Al cerrar una tarea, el rol
que la supervisó anota el desempeño real del modelo con `annotate-model`
(score 1-5, outcome y nota) en `.agents/config/model-production.yaml`,
separado del benchmark de probe; `model-auto` demueve/promueve según esa
evidencia y `production-report` compara benchmark contra producción.

## 16. SIN_REVISOR y planning determinista (T-295)

`SIN_REVISOR` en régimen desatendido **bloquea**: sin revisor no hay cierre
ni merge desatendido; solo override declarado del operador registrado en
el bypass-ledger. Nunca se reescribe el veredicto. El planning se
materializa con `materialize-sprint.sh` desde propuesta JSON aprobada,
los carriles salen de `derive-lanes.py` y el arranque es por digest
(`sprint-step.sh digest` + `check-sprint.sh --next --json`), no leyendo
los documentos completos.
