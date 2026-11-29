# Task-244: Remediación de Hallazgos del Revisor Adversarial en `design-digest.sh`, `security-scan.sh`, `verify-goal.sh` y `deliberate-plan.sh`

## Objetivo
Resolver los 4 defectos reales detectados empíricamente por `gemini-4-hydrogen-medium` (`deliberate-plan.sh --diff`) durante la verificación post-Sprint 45 en la cadena de digest de diseño, escaneo de seguridad y verificación de metas.

## Contexto técnico
Al ejecutar `deliberate-plan.sh --diff a2c4e9d~1..a2c4e9d` sobre T-239 y pruebas complementarias sobre `security-scan.sh`, el revisor adversarial identificó fallos concretos de contrato y trazabilidad:
1. `close-task.sh` invoca `design-digest.sh` antes de crear el `git commit`, pero `design-digest.sh` lee `git diff --name-only HEAD~1` y `git log -1`, provocando que el digest de T-239 (`docs/sprints/design-decisions/T-239-digest.md`) quedara contaminado con el mensaje de cierre y ficheros de T-241.
2. `verify-goal.sh` establece `SECURITY_PASS=false` cuando falla `security-scan.sh`, pero no integra esa variable en la Sección 5 (veredicto final / exit code).
3. `security-scan.sh`: en modo `--diff`, si el diff no afecta ficheros escaneables (`files_to_scan` vacío), cae en `if not files_to_scan:` y escanea todo `target_path`; además, `semgrep`/`osv-scanner` solo comprueban presencia en `$PATH` sin ejecutarse, usos en TS/JS como `process.env.NEXT_PUBLIC_*SECRET*` sin `=` literal no disparan alerta y los errores CLI devuelven `64` en lugar de `2` (o requiere unificar/documentar).
4. `deliberate-plan.sh --diff`: cuando se omite `--plan`, utiliza un `.agents/context/plan-draft.md` residual aunque pertenezca a otro `task_id` en lugar de resolver el task file correspondiente o validar coherencia de ID.

## Diseño macro aprobado en planning
> Registro vinculante del diseño acordado entre el humano y el agente durante el sprint planning.
> El Revisor Ejecutor audita el plan técnico contra esta sección: cualquier desviación gatilla ESCALADO_A_HUMANO.

- **Sprint / Fecha**: Sprint 46 / 2026-11-29
- **Diseño y arquitectura aprobados por**: Humano (Operador en Planning: "A, aprobado")
- **Decisiones e interfaces selladas**:
  - `scripts/agent/design-digest.sh` + `scripts/agent/close-task.sh`:
    - Soportar `--staged` y `--commit-msg <MSG>` en `design-digest.sh`; cuando haya cambios en staging (`git diff --cached --name-only`) o se invoque desde `close-task.sh`, capturar los ficheros reales del stage y el mensaje de cierre de la tarea activa (nunca el `HEAD` anterior).
  - `scripts/agent/verify-goal.sh`:
    - Cablear `SECURITY_PASS` en la Sección 5 para que hallazgos bloqueantes de `security-scan.sh` afecten el veredicto/código de salida (respetando un flag `--skip-security` si se necesita omisión explícita en mocks).
  - `scripts/agent/security-scan.sh`:
    - Separar explícitamente la rama `if diff_target:` de `else:` para devolver `PASS` con 0 archivos escaneados si el diff no toca ficheros aplicables.
    - Invocar de verdad `semgrep`/`osv-scanner`/`gitleaks` si están en `$PATH` (con degradación limpia si fallan o no están) y ampliar detección de secretos públicos (`process.env.NEXT_PUBLIC_*SECRET/KEY/TOKEN*`).
    - Alinear códigos de salida (`0`=clean, `1`=findings, `2`=uso inválido).
  - `scripts/agent/deliberate-plan.sh`:
    - En modo `--diff` sin `--plan`, buscar primero `.agents/tasks/task-<NUM>.md` y `.agents/tasks/_archived/task-<NUM>.md` si se aportó `--task-id`, y verificar que `.agents/context/plan-draft.md` no corresponda a un `task_id` distinto antes de usarlo como fallback.
- **Veredicto de diseño macro**: [APROBADO_EN_PLANNING]

## Caja de archivos
Archivos autorizados para modificación:
- `scripts/agent/design-digest.sh`
- `scripts/agent/close-task.sh`
- `scripts/agent/verify-goal.sh`
- `scripts/agent/security-scan.sh`
- `scripts/agent/deliberate-plan.sh`

## Skills
- `agent-os-scripts`
- `security-audit`
- `implementar-feature-dry`

## Criterios de done
- [x] `design-digest.sh` + `close-task.sh` generan digests con los archivos y mensaje propios de la tarea en stage (0 contaminación de commits previos).
- [x] `verify-goal.sh` bloquea el veredicto cuando `SECURITY_PASS=false` (salvo opt-out explícito).
- [x] `security-scan.sh --diff` sin ficheros de código escaneables no escanea todo el árbol, detecta `process.env.NEXT_PUBLIC_*SECRET*`, ejecuta herramientas opcionales si existen y usa `exit 2` en errores CLI.
- [x] `deliberate-plan.sh --diff` resuelve correctamente el task file asociado a `--task-id` sin confundirlo con borradores obsoletos de otros IDs.
- [x] Compatibilidad Linux/macOS y permisos `+x` preservados en los 5 scripts.

## Estado de aprobación y deliberación
> Este bloque lo rellena el agente durante /session-start y cierre de tarea.
> No modificar manualmente.

- [x] Deliberación técnica completada (`deliberate-plan.sh`)
  - **Veredicto del revisor**: `[CONSENSO]`
  - **Rol del revisor**: Compuerta técnica determinista (caja de archivos, tests, realidad repo, fidelidad a diseño macro).
- [x] Plan presentado al usuario (Fase 3.5)
- [x] APROBADO recibido — fecha/hora: 2026-11-29 13:33 UTC (Régimen Desatendido sellado en Planning)
- [x] Rama creada: feat/T-244-adversarial-findings-remediation
- [x] Lock activo: .agent-session.lock (T-244)
- [ ] Sesión cerrada correctamente
