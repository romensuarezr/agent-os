# Task-279: Sonda read-only de servicios desplegados (VPS + Coolify)

## Objetivo

Reenfocar la sonda de tooling hacia lo que no se autoactualiza: inventariar por SSH los contenedores de los nodos de la flota, cruzarlos con `tooling-registry.yaml` y comparar tag/versión/digest contra el upstream, sin aplicar nada. Sustituir el test T-247 dependiente de releases vivos por un fixture temporal determinista.

> ID T-279: T-274..T-278 están reservados por la rama concurrente `feat/sprint-53-opencode-delegation`. Se evita colisión al integrar ambos trabajos.

## Contexto técnico

- `check-tooling-updates.sh` resuelve solo 5 CLIs locales; 24 de 29 entradas del registro (las desplegadas) quedan `unknown`/`skipped`.
- `fleet.yaml` declara los nodos por rol (`<nodo-inferencia>`, `<nodo-orquestacion>`); ambos responden a SSH con `BatchMode=yes`.
- El registro ya declara `update_class`, `host_role`, `registry.image`, `stateful`, `secret_bearing`, `self_updates` y `adapter`.
- Los contenedores de Coolify exponen `org.opencontainers.image.version`, `coolify.resourceName` y `coolify.projectName`; las imágenes públicas permiten resolver digest anónimo (Docker Hub API / GHCR token+HEAD).
- No hay token de Coolify en el entorno local; la vía fiable es SSH + Docker, no la API.

## Diseño macro aprobado en planning

- **Sprint / Fecha**: Sprint 52 / 2026-12-13 (instrucción directa del operador: «procede»)
- **Diseño y arquitectura aprobados por**: Humano
- **Decisiones e interfaces selladas**:
  - Nuevo `scripts/ops/deployed-inventory.py`: solo lectura, determinista, sin secretos; `--declared`, `--json`, `--check`, `--strict`, `--tool`, `--host`, `--no-network`.
  - Match por imagen normalizada (`ghcr.io`, `docker.io`, `library/`) y, como fallback, por alias de contenedor / label `coolify.resourceName` / `coolify.projectName`.
  - Versión actual: tag fijado > label OCI `org.opencontainers.image.version` > digest local.
  - Upstream: GitHub releases (`registry.url` o repo derivado de GHCR) > PyPI > Docker Hub tags > GHCR tags.
  - Tags flotantes (`latest`, `main`, `hosted`, `6-alpine`): comparación por digest; tags fijados: comparación semver.
  - `self_updates: true` (Coolify) se muestra como auto-gestionado y no cuenta como actualización manual.
  - `check-tooling-updates.sh`: `--deployed` (defecto), `--local` (sonda clásica), `--generate-inbox` implica `--local`.
  - Dedup T-247: función `proposal_is_archived` + flag de diagnóstico `--dedup-check`; test con `TOOLING_ROOT_DIR` y `_archived/` sintético.
- **Veredicto de diseño macro**: APROBADO_EN_PLANNING

## Caja de archivos

- `scripts/ops/deployed-inventory.py` (nuevo)
- `tests/ops/test_deployed_inventory.py` (nuevo)
- `scripts/agent/check-tooling-updates.sh`
- `tests/validate-control-plane.sh`
- `.agents/config/tooling-registry.yaml` (correcciones de imagen y alias)
- `.agents/workflows/sprint-planning.md`
- `.agents/skills/tooling-advisor/SKILL.md`
- `changelog.md`
- `AGENTS.md` (tabla CLI)
- `docs/sprints/sprint-52.md` (alta de T-279)
- `.agents/tasks/task-279.md`

## Criterios de done

- [ ] `deployed-inventory.py --declared --json` funciona offline y no imprime secretos.
- [ ] `deployed-inventory.py --check` inventaría ambos nodos, cruza el registro y distingue actualización confirmada, al día, auto-gestionado, built local y no verificado.
- [ ] Digest local vs remoto funciona para Docker Hub y GHCR; los tags fijados comparan versión.
- [ ] `check-tooling-updates.sh` sin flags usa la sonda desplegada; `--local` conserva la sonda clásica; `--generate-inbox` sigue generando propuestas locales.
- [ ] `--dedup-check` usa un `_archived/` sintético y el test de la suite ya no depende de releases vivos.
- [ ] `tests/ops/test_deployed_inventory.py` en verde y `tests/validate-control-plane.sh` sin el fallo T-247.
- [ ] Changelog, workflow y skill actualizados.

## Estado de aprobación y deliberación

- [ ] Deliberación técnica (`deliberate-plan.sh`) — omitida: instrucción directa del operador en sesión interactiva; sin `--apply` ni mutación de servicios.
- [x] APROBADO recibido — 2026-12-13, «procede»
- [x] Rama: `feat/T-279-deployed-inventory` (worktree aislado desde `main`)
