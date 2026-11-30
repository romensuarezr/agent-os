#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/adr-advisor.sh — Agent OS
# Evaluador determinista de memoria arquitectónica ($0 tokens).
# Analiza diffs, digests de diseño y cambios de infraestructura para alertar
# sobre decisiones que ameritan formalización en docs/adrs/ (T-254).
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

if [ -f "$SCRIPT_DIR/lib/cli-help.sh" ]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/lib/cli-help.sh"
fi

show_usage() {
  if command -v show_help >/dev/null 2>&1; then
    show_help "adr-advisor.sh" \
      "bash scripts/agent/adr-advisor.sh [--task-id <ID>] [--sprint <ID>] [--diff <REF>] [--check] [--json]" \
      "Evaluador determinista de memoria arquitectónica para sugerir creación de ADRs ante cambios de alto impacto." \
      "-t, --task-id <ID>        Analiza el digest y diff de una tarea específica (ej: T-253)." \
      "-s, --sprint <ID>         Analiza las tareas y diffs de un sprint (ej: sprint-48)." \
      "-d, --diff <REF>          Analiza directamente un rango o referencia de git diff (ej: HEAD~1, origin/main)." \
      "-c, --check               Modo verificación: salida compacta sin bloquear la ejecución." \
      "--json                    Emite las recomendaciones estructuradas en formato JSON." \
      "-h, --help                Muestra esta ayuda." \
      "ejemplo: bash scripts/agent/adr-advisor.sh --task-id T-253" \
      "ejemplo: bash scripts/agent/adr-advisor.sh --sprint sprint-48 --json" \
      "ejemplo: bash scripts/agent/adr-advisor.sh --diff HEAD~3"
  else
    cat <<EOF
Uso: bash scripts/agent/adr-advisor.sh [opciones]

Opciones:
  -t, --task-id <ID>   Analiza una tarea específica (ej: T-253)
  -s, --sprint <ID>    Analiza un sprint completo (ej: sprint-48)
  -d, --diff <REF>     Analiza un ref de git diff (ej: HEAD~1)
  -c, --check          Modo verificación compacta
  --json               Salida estructurada en JSON
  -h, --help           Muestra esta ayuda
EOF
  fi
}

TASK_ID=""
SPRINT_ID=""
DIFF_REF=""
CHECK_MODE=false
JSON_MODE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      show_usage
      exit 0
      ;;
    -t|--task-id)
      TASK_ID="${2:-}"
      shift 2
      ;;
    -s|--sprint)
      SPRINT_ID="${2:-}"
      shift 2
      ;;
    -d|--diff)
      DIFF_REF="${2:-}"
      shift 2
      ;;
    -c|--check)
      CHECK_MODE=true
      shift
      ;;
    --json)
      JSON_MODE=true
      shift
      ;;
    *)
      echo "❌ Argumento no reconocido: $1" >&2
      show_usage >&2
      exit 1
      ;;
  esac
done

# Ejecución determinista del motor de asesoría en Python stdlib
python3 - "$ROOT_DIR" "$TASK_ID" "$SPRINT_ID" "$DIFF_REF" "$CHECK_MODE" "$JSON_MODE" <<'PYEOF'
import os
import sys
import json
import re
import subprocess

root_dir = sys.argv[1]
task_id = sys.argv[2]
sprint_id = sys.argv[3]
diff_ref = sys.argv[4]
check_mode = sys.argv[5].lower() == "true"
json_mode = sys.argv[6].lower() == "true"

# 1. Calcular el siguiente número de ADR disponible en docs/adrs/
adrs_dir = os.path.join(root_dir, "docs", "adrs")
max_adr = 0
existing_adrs = []
if os.path.isdir(adrs_dir):
    for fname in os.listdir(adrs_dir):
        if fname.lower().endswith(".md") and fname.lower() != "readme.md":
            existing_adrs.append(fname)
            m = re.search(r"adr-(\d{3})", fname.lower())
            if m:
                num = int(m.group(1))
                if num > max_adr:
                    max_adr = num

next_adr_num = f"{max_adr + 1:03d}"

# 2. Recopilar archivos modificados según el contexto indicado
modified_files = set()
target_label = "análisis global"

if diff_ref:
    target_label = f"diff {diff_ref}"
    try:
        cmd = ["git", "-C", root_dir, "diff", "--name-only", diff_ref]
        out = subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL)
        for line in out.splitlines():
            line = line.strip()
            if line:
                modified_files.add(line)
    except Exception:
        pass
elif task_id:
    norm_tid = task_id if task_id.startswith("T-") else f"T-{task_id}"
    target_label = f"tarea {norm_tid}"
    
    # 2a. Leer digest de diseño si existe
    digest_path = os.path.join(root_dir, "docs", "sprints", "design-decisions", f"{norm_tid}-digest.md")
    if os.path.isfile(digest_path):
        try:
            with open(digest_path, "r", encoding="utf-8") as f:
                d_content = f.read()
            m = re.search(r"## 📁 Ficheros Afectados.*?(?=\n## |\Z)", d_content, re.S)
            if m:
                for f_item in re.findall(r"-\s*`([^`]+)`", m.group(0)):
                    modified_files.add(f_item.strip())
        except Exception:
            pass
            
    # 2b. Buscar commit de la tarea en git log
    try:
        cmd = ["git", "-C", root_dir, "log", "--grep", f"{norm_tid}", "-n", "3", "--name-only", "--pretty=format:"]
        out = subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL)
        for line in out.splitlines():
            line = line.strip()
            if line:
                modified_files.add(line)
    except Exception:
        pass
elif sprint_id:
    norm_sid = sprint_id if sprint_id.startswith("sprint-") else f"sprint-{sprint_id}"
    target_label = f"sprint {norm_sid}"
    
    # Localizar sprint file
    sprint_file = None
    for cand in [
        os.path.join(root_dir, "docs", "sprints", f"{norm_sid}.md"),
        os.path.join(root_dir, "docs", "sprints", f"{norm_sid}-core.md"),
        os.path.join(root_dir, "docs", "sprints", "_archived", f"{norm_sid}.md"),
        os.path.join(root_dir, "docs", "sprints", "_archived", f"{norm_sid}-core.md"),
    ]:
        if os.path.isfile(cand):
            sprint_file = cand
            break
            
    if sprint_file:
        try:
            with open(sprint_file, "r", encoding="utf-8") as f:
                content = f.read()
            tids = re.findall(r"\|\s*(T-\d+)\s*\|", content)
            for tid in tids:
                d_path = os.path.join(root_dir, "docs", "sprints", "design-decisions", f"{tid}-digest.md")
                if os.path.isfile(d_path):
                    with open(d_path, "r", encoding="utf-8") as df:
                        m = re.search(r"## 📁 Ficheros Afectados.*?(?=\n## |\Z)", df.read(), re.S)
                        if m:
                            for f_item in re.findall(r"-\s*`([^`]+)`", m.group(0)):
                                modified_files.add(f_item.strip())
        except Exception:
            pass

# Si aún no hay ficheros, usar git status o último commit
if not modified_files:
    try:
        cmd = ["git", "-C", root_dir, "diff", "--name-only", "HEAD~1"]
        out = subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL)
        for line in out.splitlines():
            line = line.strip()
            if line:
                modified_files.add(line)
    except Exception:
        pass

# 3. Aplicar heurísticas objetivas de impacto arquitectónico
triggers = []

# Heurística A: Topología de servicios e infraestructura soberana
topology_files = [f for f in modified_files if (
    f.startswith(".agents/config/fleet") or 
    f.startswith("templates/") or 
    "docker-compose" in f or 
    f == "scripts/ops/coolify.sh"
)]
if topology_files:
    triggers.append({
        "category": "TOPOLOGY",
        "description": "Modificación de topología de nodos, servicios soberanos o infraestructura compose",
        "evidence_files": topology_files,
        "suggested_title": f"ADR-{next_adr_num}: Topología e infraestructura de servicios soberanos de flota",
        "justification": "Se modificaron configuraciones de red, templates Docker o aprovisionamiento en Coolify."
    })

# Heurística B: Contratos y herramientas CLI del Core
cli_files = [f for f in modified_files if (
    (f.startswith("scripts/agent/") and f.endswith(".sh") and not f.startswith("scripts/agent/lib/")) or
    f == "AGENTS.md"
)]
if cli_files:
    cli_names = [os.path.basename(f) for f in cli_files if f.endswith(".sh")]
    target_cli = cli_names[0] if cli_names else "CLI Core"
    triggers.append({
        "category": "CLI_CONTRACT",
        "description": "Adición o actualización sustancial de herramientas CLI y contratos operativos",
        "evidence_files": cli_files,
        "suggested_title": f"ADR-{next_adr_num}: Contrato operativo e interfaz de la herramienta CLI {target_cli}",
        "justification": "Las herramientas del core representan interfaces deterministas de primer nivel para los agentes."
    })

# Heurística C: Gobernanza, centinelas y guardas de seguridad
security_files = [f for f in modified_files if (
    f in ["scripts/agent/lib/redact.sh", "scripts/agent/lib/portable-timeout.sh", "scripts/agent/security-scan.sh"] or
    "deliberate-plan.sh" in f or
    "routing-policy.yaml" in f
)]
if security_files:
    triggers.append({
        "category": "SECURITY_GOVERNANCE",
        "description": "Alteración de centinelas de ejecución, filtros de secretos o régimen desatendido",
        "evidence_files": security_files,
        "suggested_title": f"ADR-{next_adr_num}: Endurecimiento de centinelas, gobernanza y aislamiento",
        "justification": "Garantiza la preservación de guardas de seguridad inviolables ante la autonomía desatendida."
    })

# Heurística D: Nuevas capacidades, habilidades y flujos globales
capability_files = [f for f in modified_files if (
    f.startswith(".agents/skills/") or
    f.startswith(".agents/workflows/")
)]
if capability_files:
    item_names = set()
    for f in capability_files:
        parts = f.split("/")
        if len(parts) >= 3:
            item_names.add(parts[2].replace(".md", ""))
    target_cap = list(item_names)[0] if item_names else "Nueva Capacidad"
    triggers.append({
        "category": "CAPABILITIES",
        "description": "Estandarización de nuevas habilidades o flujos de trabajo en el core",
        "evidence_files": capability_files,
        "suggested_title": f"ADR-{next_adr_num}: Estandarización de la capacidad/flujo {target_cap}",
        "justification": "Evolución del repertorio de capacidades universales desplegables en satélites."
    })

has_recommendations = len(triggers) > 0

if json_mode:
    output_data = {
        "status": "RECOMMENDATIONS_FOUND" if has_recommendations else "NO_ADR_REQUIRED",
        "target": target_label,
        "next_adr_number": next_adr_num,
        "triggers_detected": triggers,
        "recommendations_count": len(triggers),
        "total_files_analyzed": len(modified_files)
    }
    print(json.dumps(output_data, indent=2))
else:
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print(f"🏛️  ADR & DOC ADVISOR — EVALUACIÓN DE MEMORIA ARQUITECTÓNICA ({target_label.upper()})")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print(f"Archivos analizados: {len(modified_files)}")
    print(f"Siguiente ID disponible en docs/adrs/: ADR-{next_adr_num}")
    print("")

    if not has_recommendations:
        print("✅ No se detectaron disparadores que ameriten un nuevo ADR.")
        print("   Los cambios evaluados corresponden a evolución operativa o mantenimiento estándar.")
    else:
        print(f"⚠️  Se detectaron {len(triggers)} disparadores de impacto arquitectónico:")
        print("")
        for i, t in enumerate(triggers, 1):
            print(f"  {i}. [{t['category']}] {t['description']}")
            print(f"     • Título sugerido : {t['suggested_title']}")
            print(f"     • Justificación   : {t['justification']}")
            print(f"     • Evidencias ({len(t['evidence_files'])}): {', '.join(t['evidence_files'][:4])}" + ("..." if len(t['evidence_files']) > 4 else ""))
            print("")
        print("💡 Para formalizar una decisión recomendada, sigue el flujo de la habilidad:")
        print("   `adr-decision-recorder` -> Redacta la propuesta, sométela a aprobación y regístrala en docs/adrs/.")

PYEOF
