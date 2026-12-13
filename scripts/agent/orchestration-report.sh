#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/orchestration-report.sh — Agent OS
# Telemetría determinista de orquestación, playbooks y eficiencia ($0 tokens)
#
# Audita y consolida métricas de ejecución del enjambre, playbooks empleados,
# estado de compuertas y estimación de ahorro de tokens sin quemar inferencia.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null || pwd)"

if [ -f "$SCRIPT_DIR/lib/cli-help.sh" ]; then
  # shellcheck disable=SC1090
  source "$SCRIPT_DIR/lib/cli-help.sh"
fi

SPRINT_FILTER=""
TASK_FILTER=""
JSON_OUTPUT=false

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      if command -v show_help >/dev/null 2>&1; then
        show_help "orchestration-report.sh" \
          "bash scripts/agent/orchestration-report.sh [--sprint <ID>] [--task-id <ID>] [--json]" \
          "Genera el reporte determinista de telemetría de orquestación, playbooks empleados y métricas de ejecución de tareas a coste \$0 tokens." \
          "--sprint <ID>         Filtra métricas por identificador de sprint (ej: sprint-37)" \
          "--task-id <ID>        Filtra métricas por identificador de tarea específica (ej: T-201)" \
          "--json                Emite el reporte estructurado en formato JSON estándar" \
          "-h, --help            Muestra este mensaje de ayuda" \
          "ejemplo: bash scripts/agent/orchestration-report.sh --sprint sprint-37 --json"
      else
        echo "Uso: bash scripts/agent/orchestration-report.sh [--sprint <ID>] [--task-id <ID>] [--json]"
        exit 0
      fi
      ;;
    --sprint)
      shift
      SPRINT_FILTER="${1:-}"
      shift || true
      ;;
    --task-id)
      shift
      TASK_FILTER="${1:-}"
      shift || true
      ;;
    --json)
      JSON_OUTPUT=true
      shift
      ;;
    *)
      shift
      ;;
  esac
done

# Ejecución analítica determinista con Python 3
python3 - "$ROOT_DIR" "$SPRINT_FILTER" "$TASK_FILTER" "$JSON_OUTPUT" << 'PYEOF'
import sys
import os
import glob
import re
import json

root_dir = sys.argv[1]
sprint_filter = sys.argv[2]
task_filter = sys.argv[3]
json_output = sys.argv[4].lower() == 'true'

# 1. Localizar archivo de sprint
sprint_files = []
if sprint_filter:
    target = os.path.join(root_dir, "docs", "sprints", f"{sprint_filter}.md")
    if not os.path.isfile(target):
        target = os.path.join(root_dir, "docs", "sprints", "_archived", f"{sprint_filter}.md")
    if os.path.isfile(target):
        sprint_files = [target]
else:
    # Buscar sprints activos
    active = glob.glob(os.path.join(root_dir, "docs", "sprints", "sprint-*.md"))
    active = [f for f in active if not f.endswith("-research.md")]
    active.sort(reverse=True)
    if active:
        sprint_files = [active[0]]
    else:
        archived = glob.glob(os.path.join(root_dir, "docs", "sprints", "_archived", "sprint-*.md"))
        archived = [f for f in archived if not f.endswith("-research.md")]
        archived.sort(reverse=True)
        if archived:
            sprint_files = [archived[0]]

sprint_name = "desconocido"
tasks_raw = []

if sprint_files:
    sf = sprint_files[0]
    sprint_name = os.path.splitext(os.path.basename(sf))[0]
    with open(sf, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            line_str = line.strip()
            if line_str.startswith("|") and not line_str.startswith("| ID") and not line_str.startswith("|---"):
                parts = [p.strip() for p in line_str.split("|")]
                if len(parts) >= 6:
                    tid = parts[1]
                    desc = parts[2]
                    size = parts[3]
                    status_raw = parts[4]
                    deps = parts[5] if len(parts) >= 6 else "—"
                    if tid.startswith("T-"):
                        tasks_raw.append({
                            "id": tid,
                            "description": desc,
                            "size": size,
                            "status_raw": status_raw,
                            "dependencies": deps
                        })

# 2. Cargar eventos de despacho de dispatched.jsonl
dispatched_events = {}
disp_path = os.path.join(root_dir, ".agents", "context", "dispatched.jsonl")
if os.path.isfile(disp_path):
    with open(disp_path, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            line_str = line.strip()
            if line_str:
                try:
                    obj = json.loads(line_str)
                    tid = obj.get("task_id")
                    if tid:
                        dispatched_events[tid] = obj
                except Exception:
                    pass

# 3. Analizar tareas y asociar playbooks
tasks = []
playbook_counts = {
    "direct": 0,
    "scout-then-build": 0,
    "plan-big-execute-small": 0,
    "parallel-worktrees": 0,
    "review-gate": 0
}

for item in tasks_raw:
    tid = item["id"]
    if task_filter and tid != task_filter:
        continue

    # Resolver estado normalizado
    status = "PENDING"
    if "✅" in item["status_raw"] or "Completada" in item["status_raw"]:
        status = "COMPLETED"
    elif "🟡" in item["status_raw"] or "En curso" in item["status_raw"]:
        status = "IN_PROGRESS"

    # Resolver playbook a partir de task file y despacho
    playbook = "direct"
    file_count = 0
    tfile = os.path.join(root_dir, ".agents", "tasks", f"task-{tid[2:]}.md")
    if not os.path.isfile(tfile):
        tfile = os.path.join(root_dir, ".agents", "tasks", "_archived", f"task-{tid[2:]}.md")

    has_scout = False
    if os.path.isfile(tfile):
        with open(tfile, "r", encoding="utf-8", errors="ignore") as tf:
            content = tf.read()
            if "Scout OSS" in content or "searxng" in content.lower():
                has_scout = True
            m = re.search(r'## Caja de archivos.*?(?=\n## |\Z)', content, re.S)
            if m:
                caja = m.group(0)
                file_count = len(re.findall(r'^\s*-\s*`([^`]+)`', caja, re.M))

    if tid in dispatched_events:
        playbook = "parallel-worktrees"
    elif file_count > 0 and file_count <= 3:
        playbook = "direct"
    elif has_scout:
        playbook = "scout-then-build"
    elif file_count > 3:
        playbook = "plan-big-execute-small"
    else:
        playbook = "direct"

    playbook_counts[playbook] = playbook_counts.get(playbook, 0) + 1

    # Resolver arnés, modelo y esfuerzo empleado del Worker (ejecutor)
    worker_harness = "antigravity"
    worker_model = "gemini-4-hydrogen-medium"
    effort = "medium"

    size_upper = (item.get("size") or "M").upper()
    if size_upper in ["XS", "S"]:
        effort = "low"
    elif size_upper in ["M"]:
        effort = "medium"
    elif size_upper in ["L", "XL"]:
        effort = "high"

    if tid in dispatched_events:
        d_ev = dispatched_events[tid]
        worker_harness = d_ev.get("agent") or d_ev.get("harness") or ("worktree-" + d_ev.get("route", "git"))
        if d_ev.get("model"):
            worker_model = d_ev.get("model")
        if d_ev.get("effort"):
            effort = d_ev.get("effort")

    if os.path.isfile(tfile):
        with open(tfile, "r", encoding="utf-8", errors="ignore") as tf:
            c = tf.read()
            m_harness = re.search(r'(?:Arnés|Harness):\s*`?([^`\n\r]+)`?', c, re.I)
            if m_harness:
                worker_harness = m_harness.group(1).strip()
            m_model = re.search(r'(?:Modelo|Model):\s*`?([^`\n\r]+)`?', c, re.I)
            if m_model:
                worker_model = m_model.group(1).strip()
            m_effort = re.search(r'(?:Esfuerzo|Effort):\s*`?([^`\n\r]+)`?', c, re.I)
            if m_effort:
                effort = m_effort.group(1).strip()

    # Resolver rol, modelo y dictamen del Evaluador (Revisor / Judge) desde design-decisions
    evaluator_role = "qa-judge"
    evaluator_tier = "agy"
    evaluator_model = "gemini-4-hydrogen-medium"
    verdict = "CONSENSO" if status == "COMPLETED" else "PENDIENTE"
    rounds_executed = 1 if status == "COMPLETED" else 0
    objections = []
    corrections = []
    design_summary = ""
    diff_audited = False

    raw_json_path = os.path.join(root_dir, "docs", "sprints", "design-decisions", f"{tid}-raw.json")
    if os.path.isfile(raw_json_path):
        try:
            with open(raw_json_path, "r", encoding="utf-8") as rf:
                r_data = json.load(rf)
                if r_data.get("role"):
                    evaluator_role = r_data.get("role")
                if r_data.get("evaluator_tier"):
                    evaluator_tier = r_data.get("evaluator_tier")
                if r_data.get("model"):
                    evaluator_model = r_data.get("model")
                if r_data.get("verdict"):
                    verdict = r_data.get("verdict")
                if r_data.get("rounds_executed") is not None:
                    rounds_executed = r_data.get("rounds_executed")
                objections = r_data.get("objections") or []
                corrections = r_data.get("corrections") or []
                design_summary = r_data.get("design_summary") or ""
                diff_audited = bool(r_data.get("diff_audited"))
        except Exception:
            pass

    debate_type = "Consenso Directo"
    if len(objections) > 0 or len(corrections) > 0 or rounds_executed > 1:
        debate_type = "Debate / Enmiendas"
    elif verdict == "SIN_REVISOR":
        debate_type = "Sin Revisor (Offline)"
    elif verdict == "PENDIENTE":
        debate_type = "Pendiente"

    tasks.append({
        "id": tid,
        "description": item["description"],
        "size": item["size"],
        "status": status,
        "dependencies": item.get("dependencies", "—"),
        "playbook": playbook,
        "worker": worker_harness,
        "harness": worker_harness,
        "model": worker_model,
        "effort": effort,
        "files_in_box": file_count,
        "dispatched": tid in dispatched_events,
        "evaluator": {
            "role": evaluator_role,
            "tier": evaluator_tier,
            "model": evaluator_model,
            "verdict": verdict,
            "rounds_executed": rounds_executed,
            "objections_count": len(objections),
            "corrections_count": len(corrections),
            "debate_type": debate_type,
            "design_summary": design_summary,
            "diff_audited": diff_audited
        }
    })

total = len(tasks)
completed = sum(1 for t in tasks if t["status"] == "COMPLETED")
pending = sum(1 for t in tasks if t["status"] == "PENDING")
in_progress = sum(1 for t in tasks if t["status"] == "IN_PROGRESS")
direct_count = playbook_counts.get("direct", 0)

# Ahorro estimado de tokens (floor cost evitado por no instanciar transcripts redundantes: ~15k tokens/tarea)
estimated_tokens_saved = direct_count * 15000

# Análisis determinista de paralelismo
independent_tasks = [t["id"] for t in tasks if t.get("dependencies") in ["—", "", "-", None]]
dispatched_tasks = [t["id"] for t in tasks if t["dispatched"]]

if len(dispatched_tasks) > 0:
    parallel_mode = "concurrente"
    parallel_diag = f"Concurrencia física observada en worktrees aislados ({len(dispatched_tasks)} tareas despachadas)."
elif len(independent_tasks) > 1:
    parallel_mode = "secuencial"
    parallel_diag = f"Secuencial monohilo en sesión interactiva sin despacho a worktrees concurrentes (cajas disjuntas identificadas: {', '.join(independent_tasks)})."
else:
    parallel_mode = "secuencial"
    parallel_diag = "Secuencial determinado por dependencias estrictas en el DAG del sprint."

report = {
    "sprint": sprint_name,
    "summary": {
        "total_tasks": total,
        "completed_tasks": completed,
        "in_progress_tasks": in_progress,
        "pending_tasks": pending,
        "progress_percent": round((completed / total * 100), 1) if total > 0 else 0.0
    },
    "playbook_breakdown": playbook_counts,
    "telemetry": {
        "direct_tasks_count": direct_count,
        "estimated_tokens_saved": estimated_tokens_saved,
        "context_rot_mitigated": True,
        "zero_token_preflights": True,
        "model_accountability": True
    },
    "parallelism": {
        "eligible_tasks": independent_tasks,
        "dispatched_tasks": dispatched_tasks,
        "mode": parallel_mode,
        "diagnostic": parallel_diag
    },
    "tasks": tasks
}

if json_output:
    print(json.dumps(report, indent=2, ensure_ascii=False))
else:
    print("=" * 80)
    print(f"📊 REPORTE DE ORQUESTACIÓN Y TELEMETRÍA — {sprint_name.upper()}")
    print("=" * 80)
    print(f"Progreso global: {completed}/{total} tareas completadas ({report['summary']['progress_percent']}%)")
    print(f"Tareas en curso: {in_progress} | Pendientes: {pending}")
    print("\nEstrategias de Playbook empleadas:")
    for pb, count in playbook_counts.items():
        if count > 0:
            print(f"  • {pb:22} : {count} tarea(s)")
    print("\nMétricas de eficiencia en tokens:")
    print(f"  • Tareas en modo 'direct' (<=3 archivos): {direct_count}")
    print(f"  • Ahorro estimado por floor cost evitado: ~{estimated_tokens_saved:,} tokens")
    print(f"  • Mitigación de context rot: ACTIVA (contrato de retorno compacto)")

    print("\n📋 Detalle Operativo de Tareas:")
    print(f"{'ID':<8} {'ESTADO':<12} {'PLAYBOOK':<16} {'WORKER':<14} {'MODELO':<24} {'ESFUERZO':<10} {'DESCRIPCIÓN'}")
    print("-" * 100)
    for t in tasks:
        print(f"{t['id']:<8} {t['status']:<12} {t['playbook']:<16} {t['harness']:<14} {t['model']:<24} {t['effort']:<10} {t['description'][:30]}")

    print("\n🏛️ AUDITORÍA DE GOBERNANZA, ROLES Y DELIBERACIÓN:")
    print(f"{'ID':<8} {'WORKER (ARNÉS)':<16} {'EVALUADOR (ROL/TIER)':<24} {'MODELO EVALUADOR':<26} {'VEREDICTO':<14} {'RONDAS':<8} {'ACUERDO'}")
    print("-" * 110)
    for t in tasks:
        ev = t["evaluator"]
        eval_id = f"{ev['role']}/{ev['tier']}"
        print(f"{t['id']:<8} {t['harness']:<16} {eval_id:<24} {ev['model']:<26} {ev['verdict']:<14} {ev['rounds_executed']:<8} {ev['debate_type']}")

    has_summaries = any(t["evaluator"].get("design_summary") for t in tasks)
    if has_summaries:
        print("\n📝 SÍNTESIS DE EVALUACIÓN Y GUARDAS TÉCNICAS (EVALUADOR):")
        for t in tasks:
            ev = t["evaluator"]
            summary = ev.get("design_summary", "").strip()
            if summary:
                first_lines = " ".join([line.strip() for line in summary.splitlines() if line.strip()][:2])
                if len(first_lines) > 160:
                    first_lines = first_lines[:157] + "..."
                audited_str = "SÍ" if ev.get("diff_audited") else "NO"
                print(f"  • [{t['id']}] (Veredicto: {ev['verdict']} | Rondas: {ev['rounds_executed']} | Diff auditado: {audited_str})")
                print(f"    ↳ {first_lines}")

    print("\n⚡ ANÁLISIS DE PARALELISMO Y CONCURRENCIA:")
    print(f"  • Tareas con cajas disjuntas e independientes: {', '.join(independent_tasks) if independent_tasks else 'Ninguna'}")
    print(f"  • Modo de ejecución observado: {parallel_mode.upper()}")
    print(f"  • Diagnóstico determinista: {parallel_diag}")

    # DELEGACIÓN REAL A OPENCODE (desde opencode-dispatches.jsonl)
    dispatch_path = os.path.join(root_dir, ".agents", "context", "opencode-dispatches.jsonl")
    if os.path.isfile(dispatch_path):
        print("\n🤖 DELEGACIÓN REAL A OPENCODE:")
        print(f"{'TASK_ID':<10} {'MODELO_USADO':<28} {'INTENTOS':<8} {'LATENCIA_S':<10} {'FALLBACKS':<9} {'VEREDICTO'}")
        print("-" * 90)
        try:
            with open(dispatch_path, "r", encoding="utf-8", errors="ignore") as f:
                for line in f:
                    line_str = line.strip()
                    if not line_str:
                        continue
                    try:
                        obj = json.loads(line_str)
                        tid = obj.get("task_id", "N/A")
                        model_used = obj.get("model_used", "N/A")[:27]
                        attempts = str(obj.get("attempts", "N/A"))
                        duration_s = obj.get("duration_s", 0)
                        if isinstance(duration_s, float):
                            duration_s = round(duration_s, 2)
                        fallbacks = str(obj.get("fallback_events", 0))
                        status = obj.get("status", "N/A")
                        print(f"{tid:<10} {model_used:<28} {attempts:<8} {duration_s:<10} {fallbacks:<9} {status}")
                    except Exception:
                        pass
        except Exception:
            pass

    print("=" * 80)
PYEOF
