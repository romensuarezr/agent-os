# Executive Design Digest — T-241

## 🎯 Objetivo
Corregir los defectos de funcionamiento detectados en las herramientas bash del core (`close-task.sh`, `inventory-check.sh`, `generate-digest.sh`) y eliminar la deriva documental entre la documentación y el suite real de tests.

## 🏛️ Decisiones de Arquitectura y Buenas Prácticas
- **Veredicto de Deliberación**: `CONSENSO` (Rondas: 1)
- **Síntesis de Diseño**: El plan técnico para T-153 se alinea estrictamente con el diseño macro aprobado en planning y el contrato operativo del core. Aborda de forma determinista y hermética los tres vectores de contención requeridos para el Revisor agy: centinela PRE fail-closed ante working tree sucio, aislamiento de entorno mediante 'env -i' con whitelist estricta, reversión post-ejecución acotada exclusivamente al diff diferencial pre/post con escalado a humano, e incorporación del nit de gobernanza para degradar limpiamente si portable_timeout no está presente.

La caja de archivos está acotada estrictamente a los componentes necesarios ('scripts/agent/deliberate-plan.sh', 'tests/validate-control-plane.sh' y '.agents/tasks/task-153.md') y la estrategia de verificación asegura el mantenimiento del invariante de 37/37 checks en la suite de control plane sin introducir mutaciones no controladas ni riesgos de regresión.
- **Prospección Scout**: `CONFORME (sprint-45-research.md)`
  - Activos internos inspeccionados**: `scripts/agent/close-task.sh:183-194`, `scripts/agent/inventory-check.sh:163-191`, `scripts/agent/generate-digest.sh:111-120`, `scripts/agent/lib/detect-stack.sh:540`, `AGENTS.md:186`, `.agents/workflows/sprint-planning.md:472`.
  - Dictamen**: Corrección interna pura; sin dependencias externas.
- **Mensaje de Cierre**: `feat(T-238): revisor adversarial con hydrogen y auditoria de diffs`

## 🛠️ Ajustes y Arbitraje de Deliberación
- Consenso inicial sin objeciones o cerrado en modo directo.

## 📁 Ficheros Modificados y Criterio de Alcance
- `.agents/config/routing-policy.yaml`
- `.agents/tasks/_archived/task-238.md`
- `.agents/tasks/_archived/task-241.md`
- `.agents/workflows/sprint-planning.md`
- `AGENTS.md`
- `docs/architecture/deliberation-regime.md`
- `docs/sprints/design-decisions/T-238-digest.md`
- `docs/sprints/design-decisions/T-238-raw.json`
- `docs/sprints/sprint-45.md`
- `scripts/agent/close-task.sh`
- `scripts/agent/deliberate-plan.sh`
- `scripts/agent/generate-digest.sh`
- `scripts/agent/inventory-check.sh`
- `scripts/agent/lib/generate-reviewer-spec.sh`

## 🧠 Skills Declaradas y Aplicadas
- Ninguna skill adicional registrada.
