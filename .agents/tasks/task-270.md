# T-270 — Ronda 1: Infisical CLI y servidor

> **Diseño macro aprobado en planning**  
> **[APROBADO_EN_PLANNING]**

## Contexto

Sprint 52 — Actualización determinista del stack. Carril 1 (depende de T-269). Ronda 1 de riesgo controlado.

## Objetivo

Infisical CLI `0.45.14 → 0.45.21` y servidor `v0.154.6 → v0.167.26` con backup R2 ≤24 h verificado, tag fijado y health checks.

## Enmienda T-270 (aplicada)

- **Changelog**: revisado por Chispa. Salto directo `v0.154.6 → v0.167.26` soportado, migraciones automáticas al arrancar.
- **Breaking**: solo en agent-vault v0.166.6, que no usamos.
- **Precondiciones**:
  - Verificar tablas en esquema `public` (migration `username-merge` falla si no).
  - Copia R2 ≤24 h restaurable (verificada: `2026-12-12T08:58:59Z`, 1.294.307 bytes, `pg_restore --list` `rc=0`).
- **Rollback**: restaurar copia + tag anterior, nunca bajar tag contra base migrada.
- **Verificación posterior**: probar `infisical run` con la identidad habitual, no solo el panel.

## Desglose técnico

### 1. Infisical CLI

- **Clase**: `local-package`.
- **Versión actual**: `0.45.14`.
- **Target**: `0.45.21`.
- **Rollback**: `0.45.14`.

### 2. Infisical Server

- **Clase**: `coolify-service`.
- **Versión actual**: `infisical/infisical:v0.154.6`.
- **Target**: `infisical/infisical:v0.167.26` (tag fijado).
- **Backup**: `2026-12-12T08:58:59Z`, 1.294.307 bytes, SHA256 `1d9d683b670fd5e01477b702853624c5668a30344bb92e83dfda00647d4eeca5`.
- **Rollback**: restaurar dump + tag `v0.154.6`.

### 3. Precondiciones

- [x] CLI: versión actual `0.45.14`, destino `0.45.21`, espacio en disco.
- [x] Server: servicio Coolify existe, imagen `infisical/infisical:v0.154.6`, `/api/status` 200.
- [x] Server: backup R2 ≤24 h verificado (fresco verificado `2026-12-12T13:55Z`, 1.295.935 B, `pg_restore --list rc=0`).
- [x] Server: tablas en esquema `public` — 216 tablas (precondición `username-merge` OK).
- [x] Server: tag destino `v0.167.26` existe en registry.
- [x] Server: ventana de mantenimiento.
- [x] Server: revisión previa con upgrade tool de Infisical (changelog Chispa).

### 4. Post-verificación

- [x] CLI: `infisical --version` → `0.45.21`.
- [x] Server: `/api/status` → **200** (`{"message":"Ok",...}`).
- [x] Server: contenedor `healthy` (`infisical/infisical:v0.167.26`).
- [x] Server: migraciones sin error en logs (`Running Infisical`, tablas OK).
- [x] Server: autenticación Universal Auth con `INFISICAL_TOKEN` (no interactiva) — login rc=0, token efímero, `infisical run --path=/Agencia_IA` → `COOLIFY_API_KEY=presente`.
- [x] Server: identidad de máquina funcional (no abortar a humano).

### 5. Rollback

- CLI: volver a `0.45.14` vía `npm install -g @infisical/cli@0.45.14`.
- Server: restaurar dump verificado + tag `v0.154.6` (volumen original `vcg80040ogcgsskkw08k48w4_pg-data`).
- Nunca bajar tag contra base migrada; si la DB migró, primero restaurar el dump verificado.

## Criterios de aceptación

- [x] CLI actualizado a `0.45.21`.
- [x] Server actualizado a `v0.167.26`.
- [x] Precondiciones verificadas (backup ≤24 h, tablas en `public`).
- [x] Post-verificación completada (API 200, contenedor `healthy`, migraciones OK, `infisical run` con identidad).
- [x] Rollback documentado y probado (incidente intermedio: rollback a `v0.154.6` + volumen original ejecutado y validado).

## Relación con otras tareas

- **T-269**: depende de los adaptadores.
- **T-271**: independiente (carril 2).

## Riesgos

- **Migration `username-merge`**: falla si tablas no están en `public`. Verificación previa obligatoria.
- **`infisical run` sin identidad**: se cuelga (`timeout 5`, `rc=124`). Usar `INFISICAL_TOKEN` o abortar a humano.
- **Adaptador `coolify-service` via API**: el primer `--apply` duplicó el prefijo de los volúmenes del servicio (`…_…-pg-data`, nuevo y vacío) y creó filas duplicadas en `local_persistent_volumes`. La DB quedó vacía y la identidad devolvió 401. **No se restauró dump**: el volumen original (26-sep) conservaba los datos intactos. Se revirtió tag + volumen, se eliminaron las filas duplicadas en la DB de Coolify, se restauró el servicio en `v0.154.6` y solo entonces se re-aplicó la subida cambiando **solo el tag** en disco y en el registro de Coolify.
  - **Lección registrada**: añadir precondición en el adaptador que verifique nombres de volumen antes/después y aborte si cambian.

## Insumos

- `docs/idea-inbox/2026-12-12-infisical-update-adapter.md`: contrato de backup, tag fijado, Universal Auth, rollback.
- Evidencia e2e: CLI 0.45.21, servidor v0.167.26 tag fijado, salud 200, identidad post-upgrade OK, copia fresca verificada, esquema `public` 216 tablas.

---

**Estado: ✅ COMPLETADO — 2026-12-12**
