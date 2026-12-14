---
trigger: session-start
---

# Rule: Strict Workflow (Anti-Regression)

> Prioridad máxima: Control total del usuario y estabilidad de la rama principal.

## ⏸️ PAUSA OBLIGATORIA (Stop & Wait)

Solo en gates reales que requieren decisión del usuario:
- Fin de Fase 3.5 en `/session-start` (aprobación del plan)
- Detección de conflicto o riesgo no contemplado en el plan aprobado
- Cualquier acción fuera de la Caja de archivos autorizada

En estos casos:
1. Resume lo hecho en una línea.
2. Escribe: "**⏸️ ESPERANDO TU CONFIRMACIÓN**".
3. **Deténtate completamente**. No anticipes el siguiente paso.

*Única confirmación válida: Aprobación explícita ("sí", "adelante", "luz verde").*

> Fases de ejecución sin decisión pendiente no requieren pausa. Ver `silent-execution`.

## 🔄 Flujo de Git

1. **Investigación**: Evidencia basada en datos (logs, trazas), no suposiciones.
2. **Planificación (No-Code Plan)**: Crea un `implementation_plan.md` (o resumen) antes de tocar código.
3. **Feature Branches**: Nunca trabajes directamente en `main` o `staging`.
   - `git checkout -b feat/<task-id>-<perfil>` (canónico T-107; el worktree vive en `<padre>/<repo>-<task-id>/`)

   **Regla de base origin/main**: El repo principal/coordinador se mantiene siempre en `main` limpio y actualizado con `origin/main` (nunca atascado en una `feat/*` vieja). Toda worktree/rama nueva nace de `origin/main` actualizado (`git fetch origin main`), nunca de otra `feat/*` salvo dependencia explícita documentada en el task file.
4. **Verificación Pre-Push**: Todo cambio debe superar el pipeline canónico de validación local definido en [`deployment-safety.md` §4](deployment-safety.md) (compilación/tipos, tests de unidad y smoke test local) antes de dar por cerrada la tarea o solicitar promoción.

## 🚀 Aprobación de Núcleo (Core Changes)

Prohibido modificar archivos de **Diseño (UI)**, **Lógica de Negocio** o **Arquitectura** sin incluirlos explícitamente en el plan de Fase 3.5 y recibir APROBADO.

## 📋 Triaje Obligatorio Fuera de Sprint

Ante cualquier petición suelta fuera de un sprint activo:
1. Ejecutar `check-sprint.sh --check-task --task-id <T-XXX>` para verificar sprint activo
2. Si la tarea no está en el sprint activo, proponer al operador las siguientes opciones:
   - **Encajar en T-XXX abierta**: La tarea puede ser absorbida por una tarea existente no completada
   - **Añadir nueva T-XXX + task-XXX.md**: Crear la tarea y su task file con aprobación del operador
   - **Diferir a docs/idea-inbox/**: Mover la idea al inbox para su priorización futura en el próximo sprint
3. Nunca despachar trabajo fuera de sprint sin pasar por este triaje (salvo `--force-adhoc` explícito)

## Contextualización con worktree-dispatch.sh

Al usar `worktree-dispatch.sh`, la guardia de sprint activo está implementada:
- Si la tarea está en el sprint activo: se procede normally y se auto-marca `🔄 En ejecución`
- Si la tarea no está en el sprint y no se usa `--force-adhoc`: se bloquea con mensaje de 3 opciones
- Si se usa `--force-adhoc`: se emite advertencia y se continua, pero el operador asume la responsabilidad

## 🔄 Flujo Bidireccional Satélite ↔ Core

### En Satélites (Proyectos Hijos)

Cuando trabajes en un proyecto satélite (no `agent-os`), distinguir entre:

1. **Assets propios del proyecto** (no reutilizables):
   - Registrar en `.agents/config/local-assets.txt` si no son reutilizables en otros satélites.
   - `close-task.sh` ignorará los listados ahí al detectar mejoras promocionables.

2. **Mejoras/fixes reutilizables** en assets del core (`scripts/agent/`, `.agents/rules/`, `.agents/workflows/`, `.agents/skills/`):
   - Al cerrar tarea con `close-task.sh`, se emitirá aviso automático 🔔 si se detectaron cambios tocando estos assets.
   - Promover con señal estructurada (fail-closed, 100% agnóstica):
     ```bash
     bash scripts/agent/contribute.sh . <archivo> --<tipo> --signal
     # tipos: --workflow, --skill, --script, --rule
     ```
   - `contribute.sh --signal` escanea dominios/IPs/rutas `/home/`/secretos y **bloquea** si detecta literales privados no redactables. El core debe mantenerse 100% agnóstico.
   - Genera señal en `$AGENT_OS_PATH/docs/external-inbox/YYYY-MM-DD-contrib-<satelite>-<slug>.md` para revisión en core.

3. **Protección al sincronizar**:
   - Usar `bash scripts/agent/sync.sh <proyecto> --skip-customized` para preservar personalizaciones locales sin sobrescribirlas.
   - Si el satélite tiene skills propias, `sync.sh` ejecutará `generate-skills-manifest.sh --apply` para fusionar skills locales + core en `.agents/config/skills-manifest.yaml`.

### En `agent-os` (Core)

Al iniciar sesión/planificar sprint en el core:

1. Revisar `docs/external-inbox/` con `check-inbox.sh` para detectar señales `contrib-*` de satélites.
2. Integrar señales `contrib-*` revisando agnosticismo (sin IPs/dominios/rutas privadas).
3. Al planificar, considerar señales pendientes de satélites como fuente de tareas.
