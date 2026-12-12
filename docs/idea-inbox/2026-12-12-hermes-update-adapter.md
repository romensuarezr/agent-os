# Idea: Adaptador `hermes-update.sh` para reparar el source update interrumpido

- **Fecha:** 2026-12-12
- **Origen:** Contrato de adaptadores de `tooling-advisor` + warning persistente del gateway de Hermes («6 attempts») en el nodo de inferencia.
- **Estado:** ✅ RESUELTA — adaptador preexistente declarado (2026-12-12)
- **Tipo:** Tooling / Evolución de flota / Reparación de instalación fuente.
- **Herramienta:** Hermes Agent 1.0.2 (instalación git).

## Resolución (2026-12-12)

✅ **Resuelta por adaptador preexistente.** El operador ya dispone de
`~/scripts/update_hermes_fleet.sh`, que comprueba y actualiza Hermes en local,
orquestación y nodo de inferencia. Se declara como adaptador de `hermes` en
`.agents/config/tooling-registry.yaml`; **no se crea** el
`scripts/ops/hermes-update.sh` que proponía este documento.

Subcomandos que soporta hoy:

- `--check`: ejecuta `hermes update --check` en los tres nodos en paralelo.
- sin flags: ejecuta `hermes update --yes` en los tres nodos en paralelo.

No cumple todavía el contrato completo (`--apply` explícito, salida JSON,
selección por nodo, precondiciones y verificación posterior). La adaptación
mínima, sin reescribir el script, se propone en
`docs/idea-inbox/2026-12-12-hermes-update-fleet-contract.md`.

## QUÉ (tareas para el planning, no el cómo)

1. **Crear el adaptador** `scripts/ops/hermes-update.sh` con dos subcomandos
   independientes: `local` (host de trabajo) y `remote` (nodo de inferencia).
   Ninguno se ejecuta por defecto.
2. **Contrato común:** `--check` (solo lectura, salida JSON con versión actual,
   destino, modo `upgrade`/`repair`, estado del lock, servicios a reiniciar,
   precondiciones y riesgos) y `--apply` (solo con aprobación explícita para
   ese host y esa versión).
3. **`--check` usa únicamente las rutas read-only oficiales**: `hermes update
   --check` y `hermes update --plan`. Nunca ejecuta `hermes update` a secas.
4. **Registrar el adaptador** en `.agents/config/tooling-registry.yaml` cuando
   exista, sustituyendo `adapter: manual` por la ruta del script.
5. **Añadir verificación posterior y rollback** obligatorios para ambos
   subcomandos. Aprobar `local` no habilita `remote`, y viceversa.

## Por qué (Justificación y Novedades Relevantes)

El nodo de inferencia arrastra un **source update interrumpido**: el gateway
funciona, pero cada invocación de `hermes` avisa de que la actualización
automática no pudo terminar tras 6 intentos. No es una actualización de versión
pendiente —ya está en la última release— sino una **reparación del checkout**.

### Hechos verificados (2026-12-12, solo lectura)

```text
$ hermes --version
Hermes Agent v1.0.2 (2026.9.24) · stable · local 750c82d8c6ea

$ hermes update --check
hermes: a source update could not be finished automatically (6 attempts); run `hermes update` from a shell to finish it
→ Update channel: stable
✓ Up to date with the latest release (stable v1.0.2 (750c82d8c6ea)).

$ hermes update --plan
Update plan:
  Install: git (v1.0.2 @ 750c82d8)
  Profiles: default
  Running services to restart (2):
    • gateway [default] pid 938 — systemd @ 750c82d8
      restart: systemctl restart (drain-first SIGUSR1 when supported)
    • dashboard [default] pid 937 — systemd
      restart: systemctl restart (drain-first SIGUSR1 when supported)
```

Estado del lock y de la recuperación:

```text
~/.hermes/hermes-agent/.git/hermes-update.lock   (37 bytes)
  contenido: PID 2913997 / epoch 1797017319 / ct:1797017316.670
  PID 2913997: no existe
  epoch: 2026-12-11T19:28:39Z

~/.hermes/hermes-agent/.git/hermes-update-recovery/2e0157dd930767521e3f9ed1a7f61a7b59a0576d/
  (closure de recuperación presentes; no hay hermes-update-pull)
```

El gateway lleva 12 h activo y su cgroup consume `MemoryCurrent=832110592` B
(793,5 MiB). Reiniciarlo durante una actualización interrumpe a los workers de
kanban en vuelo; el plan oficial ya contempla `drain-first SIGUSR1`.

Hoy no existe adaptador declarado. Según el contrato vigente, **está prohibido
improvisar** `hermes update`, borrar el lock a mano o forzar el checkout. La
única salida es formalizar este adaptador y esperar aprobación en planning.

## Diseño propuesto del adaptador

> **Histórico:** este diseño no se implementa. La decisión vigente es la
> resolución de arriba: adaptador preexistente declarado y adaptación mínima
> del script actual.

### Subcomando `local`

- **Fuente de versión:** `hermes --version`.
- **Registro oficial:** GitHub Releases de `NousResearch/hermes-agent`.
- **`--check`:** versión actual, última release, `hermes update --check`,
  `hermes update --plan`, estado del lock (PID vivo o muerto), servicios que se
  reiniciarían y tareas de kanban en `running`.
- **Precondiciones para `--apply`:** aprobación registrada; `running=0` en el
  board; ventana de mantenimiento; copia de seguridad forzada (`--backup`, nunca
  `--no-backup`); lock ausente o con PID muerto; disco suficiente para el
  checkout y la copia.
- **Aplicación:** `hermes update --yes --backup`, un host cada vez, sin `--force`
  salvo aprobación específica. Si el lock pertenece a un PID vivo, abortar.
- **Verificación posterior:** `hermes --version`; el warning de los 6 intentos
  desaparece; `hermes update --check` sigue en «up to date»; gateway y dashboard
  `active`; `hermes kanban dispatch --dry-run --json` sin errores; smoke de una
  llamada de texto con un modelo gratuito.
- **Rollback:** restaurar la copia completa que crea `hermes update` o volver al
  commit `750c82d8c6ea` y reinstalar dependencias; verificar versión, gateway y
  dashboard; restaurar la copia de `~/.hermes` solo si la configuración quedó
  dañada.

### Subcomando `remote`

- Igual que `local`, pero por SSH al nodo de inferencia, con las mismas
  precondiciones y verificación ejecutadas en remoto.
- **Nunca** actualizar `local` y `remote` en la misma operación: cada uno tiene
  su aprobación y su ventana.

### Contrato de salida

```json
{
  "component": "local|remote",
  "mode": "upgrade|repair",
  "current": "1.0.2@750c82d8c6ea",
  "target": "1.0.2@750c82d8c6ea",
  "lock": {"pid": 2913997, "alive": false},
  "services_to_restart": ["gateway", "dashboard"],
  "kanban_running": 0,
  "preconditions": [{"name": "...", "ok": true, "detail": "..."}],
  "risk": "medium",
  "apply_allowed": false,
  "notes": "sin valores de secretos"
}
```

`--check` siempre devuelve `apply_allowed: false`; `apply_allowed` solo puede
ser verdadero con `--apply` y aprobación registrada.

## Impacto Estimado

- **Riesgo:** medio. Reinicia gateway y dashboard; puede interrumpir workers de
  kanban y conversaciones activas.
- **Ámbito:** dos hosts (local y nodo de inferencia), uno cada vez.
- **Coste de tokens:** $0 en la fase determinista.
- **Duración estimada:** minutos; el checkout pesa 4,1 GiB y el update reinstala
  dependencias.

## Hechos de entrada (verificados)

- La sonda determinista confirma Hermes `1.0.2` local y remoto, y última release
  `1.0.2`: no hay salto de versión, solo reparación.
- `hermes update --check` y `hermes update --plan` son read-only y funcionan con
  el gateway vivo.
- El lock apunta a un PID muerto del 2026-12-11T19:28:39Z.
- El plan oficial reiniciaría 2 servicios (`gateway`, `dashboard`).
- No se ha ejecutado `hermes update` ni se ha borrado el lock durante esta
  prospección.

## Descartado con motivo / Fuera de alcance

- **Ejecutar `hermes update` ahora:** viola el contrato de adaptadores y puede
  interrumpir workers; queda a la espera de aprobación.
- **Borrar `hermes-update.lock` a mano:** el update oficial ya tiene su ruta de
  recuperación; manipularlo puede dejar el checkout inconsistentemente bloqueado.
- **`--force`, `--no-backup` o `--no-gateway-restart` por defecto:** solo con
  aprobación explícita y motivo documentado.
- **Actualización automática o desatendida:** prohibida por `auto_execute: false`.
- **Actualizar local y remoto a la vez:** doble ventana de riesgo sin necesidad.
- **Cambiar de canal (`stable` → otro):** fuera del alcance de esta reparación.
- **Volcar secretos, tokens o el contenido de `~/.hermes/.env` en logs o JSON.**
