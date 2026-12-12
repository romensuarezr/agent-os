# Idea: Adaptador `infisical-update.sh` (subcomandos `cli` y `server`)

- **Fecha:** 2026-12-12
- **Origen:** Contrato de adaptadores de `tooling-advisor` + sonda determinista `check-tooling-updates.sh`.
- **Estado:** 💡 REGISTRADA, NO APROBADA
- **Tipo:** Tooling / Evolución de flota / Gobernanza de secretos.
- **Herramienta:** Infisical (CLI local y servidor en producción).

## QUÉ (tareas para el planning, no el cómo)

1. **Crear el adaptador** `scripts/ops/infisical-update.sh` con dos subcomandos
   independientes: `cli` y `server`. Ninguno se ejecuta por defecto.
2. **Contrato común:** `--check` (solo lectura, salida JSON con versión actual,
   versión destino, precondiciones y riesgos) y `--apply` (solo con aprobación
   explícita del operador para esa herramienta y esa versión). Exit codes
   estables y logs redactados.
3. **Aprobar por separado** cada componente. Una aprobación para `cli` no
   habilita `server`, y viceversa.
4. **Registrar el adaptador** en `.agents/config/tooling-registry.yaml` cuando
   exista, sustituyendo `adapter: manual` por la ruta del script.
5. **Añadir verificación posterior** obligatoria y rollback documentado para
   ambos subcomandos.

## Por qué (Justificación y Novedades Relevantes)

- **CLI actual**: `0.45.14`; **última upstream**: `0.45.21` (npm `@infisical/cli`).
- **Servidor actual**: imagen `infisical/infisical:v0.154.6` en el nodo de
  orquestación; el registro oficial es GitHub Releases de `Infisical/infisical`.
- Hoy no existe adaptador declarado. Según el contrato vigente, **está prohibido
  improvisar** `npm install -g`, cambios de tag a mano o equivalentes. La única
  salida es formalizar este adaptador y esperar aprobación en planning.
- Infisical es el gestor de secretos de la flota: una actualización del servidor
  sin copia verificada puede dejar sin credenciales a todos los satélites.

## Diseño propuesto del adaptador

### Subcomando `cli`

- **Fuente de versión:** `infisical --version`.
- **Registro oficial:** `https://registry.npmjs.org/@infisical/cli/latest`.
- **Precondiciones:** ninguna sesión interactiva abierta; `--check` no modifica
  nada; `--apply` requiere la versión destino explícita.
- **Verificación posterior:** `infisical --version` coincide; un
  `infisical run --path=/shared -- true` responde 200 sin imprimir valores;
  `tests/validate-control-plane.sh` sigue en 38/38.
- **Rollback:** reinstalar la versión anterior fijada (no `latest`) desde npm.

### Subcomando `server`

- **Fuente de versión:** imagen del contenedor en el nodo de orquestación
  (`docker ps --format '{{.Image}}' | grep '^infisical/infisical:'`).
- **Registro oficial:** GitHub Releases de `Infisical/infisical`; imagen Docker
  `infisical/infisical`.
- **Precondición bloqueante — copia reciente verificada en R2:**
  - objeto de backup presente en `<bucket-r2>` con marca de tiempo;
  - antigüedad máxima propuesta: **24 h**;
  - checksum SHA256 contrastado contra el manifiesto del backup;
  - prueba de restauración documentada en los últimos **30 días**.
  - Si falta cualquiera de las cuatro, `--apply` aborta sin tocar producción.
- **Imagen fijada por versión:** `infisical/infisical:vX.Y.Z`. **Nunca
  `latest`**, ni siquiera en `--check`.
- **Precondiciones operativas:** ventana de mantenimiento aprobada; revisar
  notas de migración de base de datos de la versión destino; snapshot del
  volumen de base de datos antes del cambio.
- **Verificación posterior:** `/api/status` responde 200; login Universal Auth
  funciona; lectura de una ruta de prueba con `infisical run` sin volcar valores;
  contenedor `healthy`; rollback probado a la imagen anterior fijada.
- **Rollback:** volver a la imagen anterior fijada por versión y restaurar el
  snapshot si la migración de BD lo exige.

### Contrato de salida

```json
{
  "component": "cli|server",
  "current": "x.y.z",
  "target": "x.y.z",
  "preconditions": [{"name": "...", "ok": true, "detail": "..."}],
  "risk": "low|medium|high",
  "apply_allowed": false,
  "notes": "sin valores de secretos"
}
```

`--check` siempre devuelve `apply_allowed: false`; `apply_allowed` solo puede
ser true con `--apply` y aprobación registrada.

## Impacto Estimado

- **Riesgo CLI:** bajo (herramienta local, rollback inmediato).
- **Riesgo servidor:** alto (gestor de secretos, migraciones de BD).
- **Ámbito:** host local + nodo de orquestación.
- **Coste de tokens:** $0 en la fase determinista.

## Hechos de entrada (verificados)

- `check-tooling-updates.sh` confirma CLI `0.45.14 → 0.45.21` (npm).
- El servidor ejecuta `infisical/infisical:v0.154.6` (imagen fijada, no `latest`).
- No existe adaptador declarado para Infisical en el manifiesto.
- El contrato de adaptadores está publicado en `.agents/skills/tooling-advisor/SKILL.md`.
- No se ha ejecutado ninguna actualización durante esta prospección.

## Descartado con motivo / Fuera de alcance

- Actualización automática o desatendida (viola la aprobación humana).
- Mezclar CLI y servidor en una sola operación (ciclos y riesgos distintos).
- Usar `latest` en el servidor (impide rollback reproducible).
- Cambiar el tag de imagen desde el panel de Coolify a mano.
- Volcar valores de secretos en logs, JSON de salida o informes.
