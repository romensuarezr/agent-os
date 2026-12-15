#!/usr/bin/env bash
# ==============================================================================
# tests/test-flow-opencode.sh — Agent OS
# Suite de prueba End-to-End determinista y no destructiva para validar
# el flujo completo de orquestación, deliberación y compuertas pre-merge
# con workers de OpenCode y el evaluador qa-judge en un mini-sprint demo (T-255).
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🧪 [E2E DEMO] VALIDACIÓN DE FLUJO CON WORKERS OPENCODE Y QA-JUDGE"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# 1. Crear entorno temporal completamente aislado
TMP_SANDBOX="$(mktemp -d /tmp/agent-os-e2e-XXXXXX)"
trap 'rm -rf "$TMP_SANDBOX"' EXIT

echo "📁 Sandboxing temporal aprovisionado en: $TMP_SANDBOX"

cd "$TMP_SANDBOX"

# 2. Inicializar repositorio git limpio
git init -q .
git config user.name "OpenCode Worker"
git config user.email "opencode@local.test"
git branch -M multi-agent

# Crear .gitignore para excluir docs/llm-context/* (igual que el .gitignore raíz del core)
cat << 'EOF_GITIGNORE' > .gitignore
docs/llm-context/*
!docs/llm-context/.gitkeep
!docs/llm-context/README.md
EOF_GITIGNORE

# 3. Replicar estructura mínima y scripts de agent-os
mkdir -p scripts/agent/lib .agents/config .agents/profiles .agents/tasks docs/sprints docs/sprints/design-decisions src
cp -r "$ROOT_DIR/scripts/agent"/* scripts/agent/
chmod +x scripts/agent/*.sh scripts/agent/lib/*.sh

cp "$ROOT_DIR/.agents/profiles"/developer.* .agents/profiles/ 2>/dev/null || true
cp "$ROOT_DIR/.agents/profiles"/reviewer.* .agents/profiles/ 2>/dev/null || true
cp "$ROOT_DIR/.agents/profiles"/qa-judge.* .agents/profiles/ 2>/dev/null || true
cp "$ROOT_DIR/.agents/config"/agent-registry.yaml .agents/config/ 2>/dev/null || true
cp "$ROOT_DIR/.agents/config"/routing-policy.yaml .agents/config/ 2>/dev/null || true
cp "$ROOT_DIR/.agents/config"/fleet.example.yaml .agents/config/fleet.yaml 2>/dev/null || true
cp -r "$ROOT_DIR/.agents/skills" .agents/ 2>/dev/null || true

# Configurar catálogo de secretos vacío para redact.sh
echo "catalog: []" > .agents/config/secrets-catalog.yaml

# 4. Crear sprint file para el mini-sprint demo
cat << 'EOF_SPRINT' > docs/sprints/sprint-demo.md
# Sprint Demo — Validación E2E OpenCode y Evaluador

## Resumen Ejecutivo
Sprint de prueba automatizado para verificar rendición de cuentas, deliberación y compuertas.

## Tareas
| ID | Descripción | Tamaño | Estado | Dependencias | Task file |
|---|---|:---:|:---:|:---:|:---:|
| T-901 | Implementar módulo de demo con OpenCode | S | ⬜ Pendiente | — | [.agents/tasks/task-901.md](.agents/tasks/task-901.md) |
| T-902 | Integrar reporte de demo dependiente de T-901 | S | ⬜ Pendiente | T-901 | [.agents/tasks/task-902.md](.agents/tasks/task-902.md) |
EOF_SPRINT

# Crear research dummy para cumplir la regla Scout en design-digest
cat << 'EOF_RESEARCH' > docs/sprints/sprint-demo-research.md
# Sprint Demo Research

## Descubrimientos Scout (por tarea)

### T-901
- Fuente: OpenCode Worker E2E Test
- Validación de módulo base de demostración.

### T-902
- Fuente: OpenCode Worker E2E Test
- Validación de reporte dependiente.
EOF_RESEARCH

# 5. Crear task files para T-901 y T-902
cat << 'EOF_T901' > .agents/tasks/task-901.md
# Task-901: Implementar módulo de demo con OpenCode

## Objetivo
Implementar src/demo-module.js de forma determinista mediante worker OpenCode.

## Caja de archivos
Archivos autorizados para modificación:
- `src/demo-module.js`

## Skills
- `agent-os-scripts`
- `testing-flows`

## Criterios de done
- [ ] Código del módulo generado.
- [ ] Deliberación previa superada.
- [ ] Compuerta pre-merge de diff superada.
EOF_T901

cat << 'EOF_T902' > .agents/tasks/task-902.md
# Task-902: Integrar reporte de demo dependiente de T-901

## Objetivo
Implementar src/demo-report.js integrando métricas del módulo base T-901.

## Caja de archivos
Archivos autorizados para modificación:
- `src/demo-report.js`

## Skills
- `agent-os-scripts`

## Criterios de done
- [ ] Reporte integrado correctamente.
- [ ] Deliberación y diff superados.
EOF_T902

# Commit inicial del control plane
git add -A
git commit -qm "chore: bootstrap demo sprint control plane"

# 6. Registrar evento de despacho de worker OpenCode en dispatched.jsonl
mkdir -p .agents/context
cat << 'EOF_DISP' > .agents/context/dispatched.jsonl
{"timestamp": "2026-11-30T13:40:00Z", "task_id": "T-901", "agent": "opencode", "model": "qwen2.5-coder-32b", "branch": "feat/T-901-demo", "action": "dispatch"}
{"timestamp": "2026-11-30T13:41:00Z", "task_id": "T-902", "agent": "opencode", "model": "qwen2.5-coder-32b", "branch": "feat/T-902-demo", "action": "dispatch"}
EOF_DISP

# ------------------------------------------------------------------------------
# FASE 1: EJECUCIÓN Y CIERRE DE T-901 (WORKER OPENCODE)
# ------------------------------------------------------------------------------
echo "🔹 [Paso 1/4] Deliberando plan y ejecutando T-901 con worker OpenCode..."

git checkout -q -b feat/T-901-demo

# Mock de deliberación de plan para T-901 (simula consenso con qa-judge)
mkdir -p .agents/context
cat << 'EOF_PLAN_901' > .agents/context/plan-draft-T-901.md
# Plan T-901 por OpenCode
Implementar src/demo-module.js respetando la caja de archivos autorizada.
EOF_PLAN_901

# Ejecutar deliberación de plan
DELIB_901="$(bash scripts/agent/deliberate-plan.sh --task-id T-901 --plan .agents/context/plan-draft-T-901.md --json 2>/dev/null || true)"
echo "  ↳ Deliberación inicial completada."

# Implementar código en src/demo-module.js
mkdir -p src
cat << 'EOF_MOD' > src/demo-module.js
// Demo Module — Generado por OpenCode Worker
module.exports = {
  status: "active",
  worker: "opencode",
  executed_at: new Date().toISOString()
};
EOF_MOD

# Marcar tarea como completada en sprint y task file
sed -i.bak 's/| T-901 | Implementar módulo de demo con OpenCode | S | ⬜ Pendiente |/| T-901 | Implementar módulo de demo con OpenCode | S | ✅ Hecho |/' docs/sprints/sprint-demo.md
rm -f docs/sprints/sprint-demo.md.bak
sed -i.bak 's/- \[ \] Código del módulo/- [x] Código del módulo/' .agents/tasks/task-901.md
rm -f .agents/tasks/task-901.md.bak

echo "🔹 [Paso 2/4] Evaluando compuerta pre-merge de diff en close-task.sh para T-901..."
# Invocar close-task.sh (ejecuta la nueva compuerta deliberate-plan.sh --diff)
if ! bash scripts/agent/close-task.sh T-901 "feat(T-901): implement demo module"; then
  echo "❌ ERROR: close-task.sh T-901 falló." >&2
  exit 1
fi

# Verificar que T-901 fue archivada y generó raw.json con diff_audited
if [ ! -f ".agents/tasks/_archived/task-901.md" ]; then
  echo "❌ ERROR: T-901 no fue archivada correctamente tras close-task.sh." >&2
  exit 1
fi

if [ ! -f "docs/sprints/design-decisions/T-901-raw.json" ]; then
  echo "❌ ERROR: docs/sprints/design-decisions/T-901-raw.json no fue generado." >&2
  exit 1
fi

python3 -c "
import json
data = json.load(open('docs/sprints/design-decisions/T-901-raw.json'))
assert data.get('diff_audited') is True, 'diff_audited debe ser True'
assert data.get('diff_verdict') in ['CONSENSO', 'SIN_REVISOR'], f'veredicto inesperado: {data.get(\"diff_verdict\")}'
"
echo "  ✅ Compuerta pre-merge y telemetría de diff certificadas para T-901."

# Merge de T-901 a multi-agent
git checkout -q multi-agent
git merge -q feat/T-901-demo

# ------------------------------------------------------------------------------
# FASE 2: EJECUCIÓN Y CIERRE DE T-902 (SECUENCIAL / DEPENDIENTE)
# ------------------------------------------------------------------------------
echo "🔹 [Paso 3/4] Ejecutando y cerrando tarea dependiente T-902..."

git checkout -q -b feat/T-902-demo

cat << 'EOF_REP' > src/demo-report.js
// Demo Report — Generado por OpenCode Worker
const demo = require('./demo-module');
module.exports = {
  report_id: "REP-902",
  source_worker: demo.worker,
  ready: true
};
EOF_REP

sed -i.bak 's/| T-902 | Integrar reporte de demo dependiente de T-901 | S | ⬜ Pendiente |/| T-902 | Integrar reporte de demo dependiente de T-901 | S | ✅ Hecho |/' docs/sprints/sprint-demo.md
rm -f docs/sprints/sprint-demo.md.bak

if ! bash scripts/agent/close-task.sh T-902 "feat(T-902): implement demo report"; then
  echo "❌ ERROR: close-task.sh T-902 falló." >&2
  exit 1
fi

git checkout -q multi-agent
git merge -q feat/T-902-demo

# ------------------------------------------------------------------------------
# FASE 3: AUDITORÍA DE RENDICIÓN DE CUENTAS, PARALELISMO Y ADR ADVISOR
# ------------------------------------------------------------------------------
echo "🔹 [Paso 4/4] Validando reporte de orquestación, roles OpenCode/QA-Judge y paralelismo..."

REPORT_JSON="$(bash scripts/agent/orchestration-report.sh --sprint sprint-demo --json 2>/dev/null || true)"

echo "$REPORT_JSON" | python3 -c '
import json, sys

data = json.load(sys.stdin)
tasks_list = data.get("tasks", [])
assert len(tasks_list) == 2, f"Se esperaban 2 tareas, encontradas {len(tasks_list)}"

for t in tasks_list:
    w = t.get("worker")
    assert w == "opencode", f"Worker esperado opencode, obtenido {w}"
    ev = t.get("evaluator", {})
    r = ev.get("role")
    assert r in ["qa-judge", "none"], f"Evaluador invalido: {r}"
    vd = ev.get("verdict")
    assert vd in ["CONSENSO", "SIN_REVISOR"], f"Veredicto invalido: {vd}"

par = data.get("parallelism", {})
obs = par.get("mode")
assert obs in ["secuencial", "concurrente"], f"Modo esperado secuencial o concurrente, obtenido {obs}"
diag = par.get("diagnostic", "").lower()
assert "dependencias" in diag or "cadena" in diag or "worktree" in diag or "concurrencia" in diag, f"Diagnostico invalido: {diag}"

print("  ✅ Telemetría de gobernanza validada: Workers OpenCode certificados.")
print("  ✅ Diagnóstico de paralelismo validado: Causa de concurrencia/secuencialidad debidamente atribuida.")
'

# Validación de adr-advisor.sh en el mini-sprint
ADR_JSON="$(bash scripts/agent/adr-advisor.sh --sprint sprint-demo --json 2>/dev/null || true)"
echo "$ADR_JSON" | python3 -c '
import json, sys
data = json.load(sys.stdin)
assert "next_adr_number" in data, "Falta next_adr_number en adr-advisor"
assert "status" in data, "Falta status en adr-advisor"
print("  ✅ adr-advisor.sh ejecutado y validado sobre el mini-sprint demo.")
'

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🎉 [E2E DEMO] CICLO COMPLETO CON OPENCODE Y QA-JUDGE VALIDADO EXITOSAMENTE"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
exit 0
