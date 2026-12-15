# Research Sprint 55 — Endurecimiento del Core: Compuertas, CI, Auditoría y Delegación

> Fecha: 2026-12-15  
> Fuente: Auditoría de puntos ciegos nº 2 (Issue #52, https://github.com/romensuarezr/agent-os/issues/52)  
> Base de planning: `main@6d0e92d`  
> Ámbito: Interno/Core — $0 tokens, desarrollo a medida, cero dependencias SaaS adicionales.  
> Herramientas de prospección: Tareas de semántica de control interno (no aplican paquetes externos ni librerías OSS de terceros; el producto son los propios scripts deterministas de Agent OS).

---

## 1. Justificación Técnica y Análisis de Puntos Ciegos (por Tarea)

### T-285 — Delegación vía arnés `opencode-dispatch.sh` con modelo de inventario vivo
- **Activos analizados**:
  - `.agents/skills/orchestrator/SKILL.md`: §6 y §6.1 contemplaban modo `direct` mono-agente en la sesión del coordinador auto-aplicable para `<=3` archivos sin confirmación humana previa.
  - `scripts/agent/opencode-dispatch.sh`: lanzador del arnés sobre worktrees con modelo explícito.
  - `.agents/config/model-inventory.yaml`: catálogo vivo de modelos gratuitos descubiertos y probados.
- **Punto ciego resuelto**:
  - La delegación a subagentes de sesión (subagentes en memoria del IDE/coordinador) carece de aislamiento git, juez `verify-goal.sh` y allowlist de archivos.
- **Decisión adoptada**:
  - Declarar `opencode-dispatch.sh` como única vía de delegación autorizada con modelo verificado (`tool_ok` ≤7d ∧ fuera de denylist).
  - El modo `direct` solo procede tras parada explícita al operador y autorización registrada en el task report.
  - Sin modelo con `tool_ok` disponible → fail-closed (parada y escalado, sin fallback silencioso).

---

### T-286 — Una sola ruta a main: worktree-merge y promote con merge-conditional ligado a SHA
- **Activos analizados**:
  - `scripts/agent/worktree-merge.sh:129-130, 331-374`: solo invocaba `verify-goal.sh`; bandera `--skip-verify` sin log; banderas `--dry-run` y `--pr` parseadas pero inertes en la ejecución (un `--dry-run` realizaba merge real).
  - `scripts/agent/promote-to-main.sh:326, 339, 355`: bypass por perfil `staging-gate` sin gate real si la rama no es staging; llamada a `merge-conditional.sh` sin `--pr`.
  - `scripts/agent/merge-conditional.sh:41-52`: verificación de CI sin comprobación de que `headRefOid == HEAD` local, ni validación nominal de checks requeridos.
- **Punto ciego resuelto (C1, C2, C6)**:
  - Rutas alternativas para alcanzar `main` eludiendo el Régimen A; merge condicional no reproducible y desvinculado del commit local real.
- **Decisión adoptada**:
  - Convergencia en `merge-conditional.sh` para toda fusión a `main`.
  - `--dry-run` en `worktree-merge.sh` 100% simulado (cero mutación git).
  - `merge-conditional.sh` valida: PR abierto, base `main`, `headRefOid == HEAD`, y checks nominales (`Suites`, `validate-control-plane`) en verde.

---

### T-287 — Revisor y cierre no autoaprobables
- **Activos analizados**:
  - `scripts/agent/deliberate-plan.sh:105, 701-706`: `--mock` e inyecciones de `AGY_BIN_OVERRIDE` / `ORCA_BIN_OVERRIDE` utilizables sin bandera de test-mode registrada.
  - `scripts/agent/close-task.sh:132-148, 281-282, 325`: marca `✅` en el sprint file antes de verificar el juez; `SIN_REVISOR` deja pasar el cierre; `git add -A` ciego antes del commit.
  - `scripts/agent/close-sprint.sh:302`: `FORCE=1` archiva tareas sin asentar motivo en el historial.
- **Punto ciego resuelto (C3, C10)**:
  - Posibilidad de autoaprobar planes y tareas saltándose al revisor o cerrando tareas fallidas.
- **Decisión adoptada**:
  - `deliberate-plan.sh`: rechazar mocks y overrides a menos que `AGENT_OS_TEST_MODE=1` esté activo y auditado.
  - `close-task.sh`: verificar que el juez retorne `PASS` antes de modificar el task file y marcar `✅`; bloquear cierre si el veredicto es `SIN_REVISOR` en régimen desatendido; stagear solo los archivos de la caja declarada.
  - `close-sprint.sh`: asentar obligatoriamente el motivo de `FORCE=1` en commit y sprint file.

---

### T-288 — Juez desacoplado desde la base protegida y `--strict` real
- **Activos analizados**:
  - `scripts/agent/verify-goal.sh:55, 100-103, 208-228, 397-412`: `--strict` era no-op; omisiones `--skip-*` toleradas; diff vacío evaluaba a `PASS`; escáner ausente ponía `SECURITY_PASS=true`.
  - `scripts/agent/merge-conditional.sh:59, 72-75`: ejecutaba `verify-goal.sh` y `security-scan.sh` del propio árbol bajo revisión, permitiendo que un PR modifique y relaje su propio juez.
- **Punto ciego resuelto (C4, C5)**:
  - Manipulación del evaluador desde el código evaluado y falsos positivos de meta cumplida.
- **Decisión adoptada**:
  - `merge-conditional.sh` extrae y ejecuta los scripts de validación desde la base canónica (`origin/main`).
  - `verify-goal.sh --strict`: diff vacío = `FAIL`; omisiones prohibidas = `FAIL`; fallo o ausencia de escáner de seguridad = `FAIL`.

---

### T-289 — Registro obligatorio de bypasses, saneamiento de worktrees y robustez de despacho
- **Activos analizados**:
  - `scripts/agent/worktree-dispatch.sh:130-152, 295, 375-379`: omisión de sprint no daba error (plan-gate no corría); `--force-adhoc` sin registro en ledger; `rm -rf` indiscriminado sobre cualquier ruta con `--force --path`.
  - `scripts/agent/opencode-dispatch.sh:445-468, 708`: registros JSONL no auditados contra `git worktree list`; `AGENT_OS_TEST_MODE=1` desactivaba gates sin log.
- **Punto ciego resuelto (C7, C8, C9)**:
  - Operaciones fuera de control (worktrees flotantes, bypasses no rastreados y comandos destructivos sobre rutas arbitrarias).
- **Decisión adoptada**:
  - Crear biblioteca `scripts/agent/lib/log-bypass.sh` que asiente todo bypass en `.agents/context/bypass-ledger.jsonl`.
  - Exigir sprint activo en `worktree-dispatch.sh` o registrar motivo formal.
  - Acotar `rm -rf` únicamente a worktrees registrados dentro de `.worktrees/`.
  - Validar contra `git worktree list` y asegurar modelo contra denylist de la base.

---

### T-290 — CI robusto: runner Python con conteo de tests >0 e inventario único
- **Activos analizados**:
  - `tests/ops/test_web_compliance_geo.py`: no tenía bloque de entrada `if __name__ == '__main__': unittest.main()`; al correrlo con `python3`, salía con 0 sin ejecutar tests.
  - `.github/workflows/ci.yml`: pasos dispersos de ejecución de tests con discrepancias en descubrimiento.
- **Punto ciego resuelto (C1 CI)**:
  - Falsos positivos de CI verde donde los tests no se estaban ejecutando realmente.
- **Decisión adoptada**:
  - Añadir punto de entrada `unittest.main()` a `test_web_compliance_geo.py`.
  - Crear runner `tests/run-all-python-tests.py` que descubra suites y exija conteo de pruebas `Ran N tests` con `N > 0`.
  - Unificar la invocación en GitHub Actions.

---

### T-291 — Escáner con redacción estricta, detección precisa e ignores justificados
- **Activos analizados**:
  - `scripts/agent/security-scan.sh:280-316, 442, 465`: imprimía el snippet con el secreto en texto plano en la salida de consola al fallar.
  - `tests/validate-control-plane.sh:156-160`: mostraba igualmente el valor detectado.
  - `.security-scan-ignore`: supresión laxa por coincidencia parcial de texto; exención global de variables como `NEXT_PUBLIC_*` aunque contuvieran `SERVICE_ROLE_KEY`.
- **Punto ciego resuelto (C2, C3 CI)**:
  - Fuga de secretos en los logs de error de CI/consola y filtros de exclusión no justificados.
- **Decisión adoptada**:
  - Canalizar toda salida de secretos detectados a través de `scripts/agent/lib/redact.sh`.
  - Bloquear variables con nombres sensibles incluso si llevan prefijo `NEXT_PUBLIC_`.
  - Formato estricto para `.security-scan-ignore`: `ruta:regla # justificación (expira: YYYY-MM-DD)`.
  - Fixtures de prueba en `tests/fixtures/security/`.

---

### T-292 — Sincronización honesta: `sync.sh` con exit parcial honesto y ledger bloqueante
- **Activos analizados**:
  - `scripts/agent/sync.sh:715-724`: tras errores u omisiones en la copia de activos, avanzaba la marca de `last-sync.md` y salía con código 0.
  - Sobrescritura de configuraciones locales críticas (`model-denylist.yaml`) y borrado preventivo ciego.
- **Punto ciego resuelto (C4, C5, C6 CI)**:
  - Falsos reportes de sincronización completa en satélites y fosilización de estados divergentes.
- **Decisión adoptada**:
  - `sync.sh` retorna código no nulo ante omisiones o errores parciales.
  - `last-sync.md` retiene el estado previo y no avanza versión si hubo fallos.
  - Backups preventivos antes de sobreescribir archivos de configuración.

---

### T-293 — Release determinista: rango validado, deduplicación de notas y `--target` por SHA
- **Activos analizados**:
  - `scripts/agent/update-changelog.sh:61-65`: cálculo de rango de commits desde el último tag sin validar `PREV_TAG == v$CURRENT_VERSION`; ante tags faltantes arrastraba todo el historial acumulado; notas duplicadas por commits gemelos.
  - `scripts/agent/close-sprint.sh:361-386` y `scripts/agent/promote-to-main.sh:724-739`: invocaban `gh release create` sin `--target <SHA>` ni verificación de que `HEAD` esté en `origin/main`.
- **Punto ciego resuelto (Release v1.49.0)**:
  - Changelog desalineado con cientos de líneas históricas duplicadas y tags apuntando a commits no autorizados.
- **Decisión adoptada**:
  - Extraer lógica unificada a `scripts/agent/lib/release-notes.sh`.
  - Validar existencia y continuidad del tag inmediatamente anterior; abortar si falta.
  - Deduplicar commits en las notas según asunto normalizado.
  - Exigir `gh release create --target <SHA>` tras validar push canónico.

---

## 2. Inventario de Dependencias e Invariantes

- **Sin dependencias externas**: Todos los componentes se implementan en Bash (POSIX compatible) o Python estándar (`unittest`), manteniendo coste $0 tokens en su ejecución determinista.
- **Invariante de base protegida**: El código bajo prueba nunca ejecuta sus propias compuertas de evaluación; las herramientas de compuerta se resuelven contra la rama `origin/main`.
- **Invariante de registro**: Todo bypass de seguridad, test o workflow queda asentado de forma persistente y no repudiable en `.agents/context/bypass-ledger.jsonl`.
