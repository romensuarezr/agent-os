# T-269 — Adaptadores deterministas por clase

> **Diseño macro aprobado en planning**  
> **[APROBADO_EN_PLANNING]**  
> **[EN_EJECUCIÓN] 2026-12-12**

## Contexto

Sprint 52 — Actualización determinista del stack. Carril 1 (depende de T-268).  
**Restricción crítica**: Sin `--apply` contra servicios reales. La primera aplicación real es T-270.

## Objetivo

Implementar adaptadores deterministas por clase (`coolify-service`, `docker-service`, `local-package`) con `--check`/`--apply`/`--json`, precondiciones, post-verificación y rollback; checker registry-driven.

## Condiciones de esta tarea

1. **Solo pruebas**: `--check` y stubs; ningún `--apply` contra servicios reales.
2. **Token Coolify**: Sale de Infisical vía `infisical run`. Si no está, parar y reportar al operador.
3. **Sin adaptador declarado**: Checker propone en idea-inbox y no improvisa.
4. **Tests**: Salidas literales de ejemplo; validación de formato JSON.
5. **Pausa para revisión**: Antes de T-270.

## Desglose técnico

### 1. CLI de adaptadores por clase

**Nombre**: `scripts/ops/stack-update.sh`  
**Subcomandos**: `coolify-service`, `docker-service`, `local-package`  
**Contrato**: `--check`, `--apply`, `--json`, `--target`, `--confirm`, `--rollback`

### 2. Contrato `--check`

- **Solo lectura**.
- **Salida JSON** con: `current`, `target`, `update_available`, `stateful`, `preconditions[]`, `risk`, `apply_allowed: false`, `message`.
- **Exit codes**: `0` (sonda completada), `20` (precondición bloqueante), `30` (error no precondición).

### 3. Contrato `--apply`

- **Exige**: `--target <versión>` y `--confirm`.
- **Sin ambos, no toca nada**.
- **Salida JSON** con: `applied`, `target`, `post_verification`, `error`.
- **Exit codes**: `0` (éxito), `30` (fallo de aplicación), `40` (fallo de post-verificación).

### 4. Precondiciones por clase

| Clase | Precondiciones |
|---|---|
| `coolify-service` | `INFISICAL_TOKEN` configurado, servicio en Coolify, tag actual coincide, salud OK, backup ≤24h verificado, tag destino existe, compose sin backend-go. |
| `docker-service` | Dockerfile y compose existen, contenedor saludable, imagen existente, rollback versión fijada. |
| `local-package` | Paquete/binario instalado, versión actual y destino detectables, espacio en disco suficiente, rollback a versión fijada posible. |

### 5. Post-verificación por clase

| Clase | Post-verificación |
|---|---|
| `coolify-service` | `/api/status` HTTP 200, contenedor `healthy`, logs sin errores de migración. |
| `docker-service` | Contenedor `healthy`, endpoint de salud 200, logs sin errores. |
| `local-package` | Versión instalada coincide, comando ejecutado sin error. |

### 6. Rollback

- Se registra el estado anterior (tag/digest, versión, snapshot).
- `--rollback` restaura el estado previo.
- Para `coolify-service`: rollback completo exige restaurar copia de seguridad R2 (snapshot previo ≤24h).

### 7. Checker registry-driven

- `check-tooling-updates.sh` lee `tooling-registry.yaml`.
- Si no hay adaptador declarado → propone en idea-inbox.
- No se improvisa sin adaptador.

## Desarrollo por clase

### A. coolify-service

**CLI**: `scripts/ops/stack-update.sh coolify-service <uuid> [opciones]`

**Precondiciones**:
- Servicio existe en Coolify.
- Tag actual coincide con versión declarada.
- Salud actual OK (`/api/status` 200).
- Backup verificado ≤24 h para estado.
- Tag destino existe en Docker Hub.
- Token Infisical disponible (`INFISICAL_TOKEN` o `infisical run`).

**Post-verificación**:
- `/api/status` HTTP 200.
- Contenedor `healthy`.
- Logs sin errores de migración.

**Rollback**:
- Restaurar dump verificado + tag anterior.
- Para rollback completo: restaurar copia de seguridad R2 (snapshot previo ≤24h).

**Stubs para tests**:
- `--check` stub: servicio existe, health OK, backup ≤24 h.
- `--apply` stub: actualización simulada, post-verificación OK.

### B. docker-service

**CLI**: `scripts/ops/stack-update.sh docker-service <compose-path> [opciones]`

**Precondiciones**:
- Contenedor y compose existen.
- Imagen actual identificada.
- Snapshot del volumen para estado.
- Tag destino existe en Docker Hub.
- Salud actual OK.

**Post-verificación**:
- Contenedor `healthy`.
- Endpoint de salud 200.
- Logs sin errores.

**Rollback**:
- `docker compose down` + restore snapshot + `docker compose up -d`.

**Stubs para tests**:
- `--check` stub: compose y contenedor existen, health OK.
- `--apply` stub: pull imagen simulada, health check OK.

### C. local-package

**CLI**: `scripts/ops/stack-update.sh local-package <name> [opciones]`

**Precondiciones**:
- Paquete/binario instalado.
- Versión actual y destino detectables.
- Espacio en disco suficiente.
- Rollback a versión fijada posible.

**Post-verificación**:
- Versión instalada coincide.
- Salida de comando es esperada.

**Rollback**:
- `npm install <name>@<version>` revertido.
- `apt-get install <name>=<old-version>` revertido.

**Stubs para tests**:
- `--check` stub: paquete existe, versión actual y destino detectables.
- `--apply` stub: paquete actualizado, salida esperada.

## Tests

- **`tests/ops/test_stack_updates.sh`**: suite de pruebas que ejecuta `--check` y `--apply` simulados y difiere contra JSON esperados.
- **Stubs**: `tests/stubs/*.sh` para docker, curl, npm, http, infisical.
- **Expected JSON**: `tests/expected/*.json` con respuestas literales de los stubs.

## Estado

**Completada** — Adaptadores deterministas con `--apply` simulado y tests 7/7 PASS. Sin `--apply` real contra servicios. Precondiciones T-270 verificadas (solo falta token/secretos). Preparado para revisión antes de T-270.

## Cierre formal 2026-12-12 (reconciliación)

- Ejecutada el 2026-12-12 (adaptadores `stack-update-*.sh`, `tests/ops/test_stack_updates.sh` PASS en las 3 clases, `--apply` solo simulado) pero sin marcar en el sprint ni archivar.
- Reconciliación: checker `check-tooling-updates.sh` registry-driven (29 herramientas; `docker-hub` skipped sin red, `network_errors_count=0`, los 5 clásicos intactos).
- Nota: `tests/validate-control-plane.sh` check 9 (T-247) ya fallaba en baseline `main` (propuestas hermes 1.0.3 / glances 5.0.0 sin archivar); preexistente, no regresión.

