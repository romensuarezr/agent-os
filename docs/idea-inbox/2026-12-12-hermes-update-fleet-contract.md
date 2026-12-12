# Idea: Adaptar `update_hermes_fleet.sh` al contrato `--check`/`--apply`/JSON

- **Fecha:** 2026-12-12
- **Origen:** Cierre de `docs/idea-inbox/2026-12-12-hermes-update-adapter.md` por adaptador preexistente + auditoría de contrato de `tooling-advisor`.
- **Estado:** 💡 REGISTRADA, NO APROBADA
- **Tipo:** Tooling / Adaptación mínima de script local.
- **Herramienta:** Hermes Agent 1.0.2.
- **Script existente:** `~/scripts/update_hermes_fleet.sh` (local, no vive en el repo del core).

## QUÉ (tareas para el planning, no el cómo)

1. **Adaptar, no reescribir**, `~/scripts/update_hermes_fleet.sh` para que cumpla
   el contrato de adaptadores:
   - `--check` con salida JSON (versión actual, destino, modo, precondiciones y
     riesgos; `apply_allowed: false`).
   - `--apply` explícito para mutar, con aprobación del operador y un solo nodo
     por ejecución.
   - `--json` en ambos modos.
2. **Mantener intactos** el listado de nodos, las opciones SSH, el manejo de
   logs temporales y el código de salida actual.
3. **Añadir precondiciones** antes de mutar: `running=0` en kanban, gateway y
   dashboard activos, lock de actualización sin PID vivo.
4. **Forzar copia de seguridad** (`hermes update --yes --backup`) y verificación
   posterior (versión, warning desaparecido, gateway activo, `update --check`
   al día).
5. **No borrar el lock a mano**: si el PID sigue vivo, abortar; si está muerto,
   dejar que `hermes update` ejecute su ruta oficial de recuperación.
6. **Actualizar el manifiesto** cuando la adaptación esté aprobada e
   implementada: `adapter_contract: full`.

## Por qué (Justificación y Novedades Relevantes)

El script actual es válido como herramienta personal, pero **no cumple el
contrato** que el propio manifiesto exige para que un agente lo invoque sin
improvisar:

| Contrato `tooling-advisor` | Estado actual |
|---|---|
| `--check` con JSON | `--check` existe, pero imprime texto |
| `--apply` explícito | No existe; la invocación sin flags ejecuta `hermes update --yes` |
| Aprobación por herramienta/versión | No hay gate; actualiza los tres nodos a la vez |
| Precondiciones y riesgos | No comprueba kanban, gateway ni lock |
| Copia previa | Depende del backup por defecto de Hermes; no fuerza `--backup` |
| Verificación posterior | Solo imprime la versión; no valida gateway ni warning |
| Salida estructurada | No hay JSON |

El nodo de inferencia arrastra un source update interrumpido: el lock apunta al
PID `2913997` (muerto, `2026-12-11T19:28:39Z`) y `hermes update --check` dice
que ya está en la última release. Es un caso de **reparación**, no de salto de
versión. Antes de usar el script para eso, conviene que el contrato sea
explícito.

## Diseño de la adaptación (mínima y aditiva)

### Flags

```text
update_hermes_fleet.sh --check [--json]
update_hermes_fleet.sh --apply --node <local|orquestacion|inferencia> [--json]
```

- `--apply` sin `--node` aborta: una aprobación no autoriza los tres nodos.
- La invocación sin flags se conserva como **legado** con aviso en stderr; el
  agente usa siempre `--check` o `--apply`.
- El nombre `inferencia` mapea al nodo de inferencia; no se escriben hostnames
  en la salida JSON.

### Salida `--check` (JSON)

```json
{
  "generated_at": "2026-12-12T10:15:40Z",
  "mode": "check",
  "apply_allowed": false,
  "nodes": {
    "local": {"current": "1.0.2@750c82d8c6ea", "latest": "1.0.2", "state": "up-to-date"},
    "orquestacion": {"current": "1.0.2@750c82d8c6ea", "latest": "1.0.2", "state": "up-to-date"},
    "inferencia": {"current": "1.0.2@750c82d8c6ea", "latest": "1.0.2", "state": "repair-pending",
                   "lock": {"pid": 2913997, "alive": false},
                   "kanban_running": 0}
  },
  "risk": "medium",
  "notes": "sin valores de secretos"
}
```

### Precondiciones de `--apply`

- `--node` presente y aprobación registrada por el operador.
- `hermes kanban stats` con `running: 0` en el nodo objetivo.
- Gateway y dashboard activos (o ventana de mantenimiento aprobada).
- Lock ausente o con PID muerto.
- Espacio suficiente para el checkout (4,1 GiB) y la copia.
- `--backup` forzado; nunca `--no-backup`.

### Verificación posterior

- `hermes --version` responde y el warning de los 6 intentos desaparece.
- `hermes update --check` sigue en «up to date».
- Gateway y dashboard `active`.
- `hermes kanban dispatch --dry-run --json` sin errores y `running: 0`.
- El JSON de `--apply` incluye el resultado por nodo y un exit code distinto de
  cero si la verificación falla.

### Rollback

- Restaurar la copia completa que crea `hermes update` o volver al commit
  `750c82d8c6ea` y reinstalar dependencias.
- Verificar versión, gateway y dashboard; restaurar la copia de `~/.hermes` solo
  si la configuración quedó dañada.
- No borrar el lock manualmente en ningún caso.

## Impacto Estimado

- **Riesgo:** bajo en `--check`; medio en `--apply` (reinicia servicios del nodo
  objetivo).
- **Ámbito:** un script local; sin cambios en el core ni en el manifiesto hasta
  que se apruebe e implemente.
- **Coste de tokens:** $0 en la fase determinista.

## Hechos de entrada (verificados)

- El script existe en `~/scripts/update_hermes_fleet.sh` y es ejecutable.
- Soporta `--check` y el modo mutante sin flags; no soporta `--apply` ni JSON.
- Actualiza `local`, orquestación y nodo de inferencia en paralelo.
- El lock del nodo de inferencia apunta a un PID muerto del 2026-12-11T19:28:39Z.
- `hermes update --check` confirma que la versión ya es la última (`1.0.2`).
- No se ha modificado ni ejecutado el script durante esta prospección.

## Descartado con motivo / Fuera de alcance

- **Reescribir el script desde cero:** pierde el conocimiento operativo y el
  manejo de logs ya probado; la adaptación es aditiva.
- **Crear otro wrapper en `scripts/ops/`:** el adaptador es el script local del
  operador; el manifiesto lo referencia por ruta.
- **Actualización automática o desatendida:** prohibida por `auto_execute: false`.
- **Aplicar a los tres nodos en paralelo:** cada nodo requiere su aprobación y
  su ventana.
- **Borrar el lock o forzar el checkout a mano:** se usa la ruta oficial.
- **Volcar secretos, tokens o el contenido de `~/.hermes/.env` en logs o JSON.**
