# Task-266: Capa 3 — Combos OmniRoute: verificación Ollama + fallback forzado seguro

## Objetivo
Verificar por API que ningún combo de producción contiene Ollama; probar combos con `--tools`, modelo servido, latencia y fallback forzado con reversión garantizada; corregir runbook.

## Contexto técnico
- **Estado de partida**: `mistral-nemo:12b` ya retirado hoy de `gratuito`, `calidad`, `blog`; los tres probados OK después. **No repetir la retirada.**
- Runbook `docs/runbooks/omniroute-configuracion.md` aún menciona `mistral-nemo:12b`: corregir si API confirma ausencia.
- Combos producción: `gratuito`, `calidad`, `blog`, `codigo` y cualquier otro que liste la API.

## Diseño macro aprobado en planning
- **Sprint / Fecha**: Sprint 51 / 2026-12-11 — Régimen Desatendido.
- **Decisiones selladas (enmienda 2 + nota Ollama)**:
  1. **Verificación primero**: listar combos/modelos por API de gestión. Solo si aparece Ollama: snapshot → retirada → verificación → rollback si falla.
  2. **Fallback forzado definido ANTES de ejecutar** (este task file + evidencia previa a tocar nada):
     - Mecanismo: combo efímero de prueba creado vía API de gestión con 2 entradas gratuitas verificadas `[primario, secundario]` (`primary`/`secondary`), **nunca sobre combos de producción**. Forzar fallo del primario vía la llave que exponga la API (p. ej. deshabilitar/quitar temporalmente dentro del combo efímero u orden inverso en un segundo combo efímero); si la API no expone forzado seguro, se usa combo efímero con primario = modelo que devuelve error conocido solo en el combo efímero y se observa `model_served` del secundario.
     - Snapshot previo: export completo de combos (JSON redactado, sin claves) + hash; verificar hash antes/después — si difiere producción fuera de lo previsto → **abortar a humano**.
     - Reversión: borrar combo(s) efímero(s); verificar por API que el conjunto de combos de producción = snapshot (hash) y probe `--tools` OK en cada combo de producción tocado por la prueba (ninguno debería tocarse).
     - Limpieza fallida del efímero → **abortar a humano** con snapshot adjunto, no seguir.
  3. Ningún combo puede cerrar con un modelo sin tool calling verificado.

## Caja de archivos
- `docs/runbooks/omniroute-configuracion.md`
- `docs/sprints/sprint-51.md` (evidencia capa 3 + protocolo fallback)
- Artefactos efímeros: combos de prueba vía API (creación/borrado), snapshots locales no commiteados con secretos

## Criterios de done
- [ ] Listado API de combos: cero Ollama (o protocolo retirada+rollback ejecutado y verificado).
- [ ] Cada combo producción: `--tools`, servido, latencia, cuota.
- [ ] Fallback forzado ejecutado solo sobre combo efímero, con reversión y verificación post-limpieza OK.
- [ ] Runbook corregido (sin `mistral-nemo:12b` si no está); deliberación sin ESCALADO.

## Anomalías → abortar a humano (fail-closed)
Auth de gestión inválida (401/403), snapshot alterado/hash mismatch, cambio inesperado en producción, limpieza del efímero fallida, 429 con `retry-after`. Ante cualquier anomalía: parar, dejar producción = snapshot, escalar con evidencia.

## Estado de aprobación y deliberación
- [ ] Deliberación técnica completada — Veredicto: `PENDIENTE`
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — 2026-12-11
- Dependencia: T-264
