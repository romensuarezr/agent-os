#!/usr/bin/env bash
# ==============================================================================
# generate-skills-manifest.sh — Generador determinista de skills-manifest.yaml
# ==============================================================================
# Escanea `.agents/skills/*/SKILL.md` y genera de forma declarativa y reproducible
# el catálogo `.agents/config/skills-manifest.yaml`.
#
# Uso:
#   bash scripts/agent/generate-skills-manifest.sh [--check|--apply|--json]
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"

for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "generate-skills-manifest.sh" \
      "bash scripts/agent/generate-skills-manifest.sh [--check|--apply|--json]" \
      "Escanea las habilidades en .agents/skills/ y regenera declarativamente .agents/config/skills-manifest.yaml." \
      "--check                  Verifica si skills-manifest.yaml está al día sin mutaciones (exit 0 al día, exit 1 si hay drift)" \
      "--apply                  Regenera y escribe .agents/config/skills-manifest.yaml de forma determinista" \
      "--json                   Emite resumen en formato JSON con métricas de cobertura de skills" \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/generate-skills-manifest.sh --check" \
      "ejemplo: bash scripts/agent/generate-skills-manifest.sh --apply" \
      "ejemplo: bash scripts/agent/generate-skills-manifest.sh --json"
    exit 0
  fi
done

ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

MODE="check"
while [ $# -gt 0 ]; do
  case "$1" in
    --check)
      MODE="check"
      shift
      ;;
    --apply)
      MODE="apply"
      shift
      ;;
    --json)
      MODE="json"
      shift
      ;;
    *)
      echo "❌ ERROR: Argumento no reconocido: $1" >&2
      echo "Uso: bash scripts/agent/generate-skills-manifest.sh [--check|--apply|--json]" >&2
      exit 2
      ;;
  esac
done

python3 -c '
import os, sys, yaml, json

root = sys.argv[1]
mode = sys.argv[2]

skills_dir = os.path.join(root, ".agents", "skills")
manifest_path = os.path.join(root, ".agents", "config", "skills-manifest.yaml")

existing_data = {}
existing_skills = {}
if os.path.isfile(manifest_path):
    try:
        with open(manifest_path, "r", encoding="utf-8") as f:
            existing_data = yaml.safe_load(f) or {}
            existing_skills = existing_data.get("skills", {}) or {}
    except Exception:
        existing_skills = {}

scanned_skills = {}

if os.path.isdir(skills_dir):
    for entry in sorted(os.listdir(skills_dir)):
        skill_path = os.path.join(skills_dir, entry)
        if not os.path.isdir(skill_path):
            continue
        skill_md = os.path.join(skill_path, "SKILL.md")
        if not os.path.isfile(skill_md):
            continue

        desc = ""
        try:
            content = open(skill_md, "r", encoding="utf-8").read()
            if content.startswith("---"):
                parts = content.split("---", 2)
                if len(parts) >= 3:
                    fm = yaml.safe_load(parts[1]) or {}
                    desc = fm.get("description", "")
            if not desc:
                lines = [l.strip() for l in content.splitlines() if l.strip() and not l.startswith("---")]
                for l in lines:
                    if not l.startswith("#"):
                        desc = l
                        break
        except Exception:
            desc = ""

        desc = " ".join(desc.split()).strip()

        if entry in existing_skills and isinstance(existing_skills[entry], dict):
            scanned_skills[entry] = dict(existing_skills[entry])
            if not scanned_skills[entry].get("description") and desc:
                scanned_skills[entry]["description"] = desc
        else:
            new_entry = {}
            content_lower = content.lower() if "content" in locals() else ""
            if any(k in entry for k in ["coolify", "cloudflare", "brevo", "twenty", "infisical", "remote", "docker"]) or \
               any(k in content_lower for k in ["docker", "coolify", "cloudflare", "vps", "ssh"]):
                new_entry["scope"] = "infra"
                infra_list = []
                for inf in ["coolify", "docker", "cloudflare", "brevo", "twenty", "infisical"]:
                    if inf in entry or inf in content_lower:
                        infra_list.append(inf)
                if infra_list:
                    new_entry["infra"] = sorted(list(set(infra_list)))
            elif any(k in entry for k in ["nextjs", "react", "vue", "tailwind", "ui"]):
                new_entry["scope"] = "stack"
            else:
                new_entry["scope"] = "universal"

            new_entry["description"] = desc or f"Habilidad {entry} de Agent OS."
            scanned_skills[entry] = new_entry

new_manifest = {
    "version": existing_data.get("version", "1.0.0"),
    "skills": {k: scanned_skills[k] for k in sorted(scanned_skills.keys())}
}

HEADER = """# ==============================================================================
# Agent OS — Skills Catalog & Classification Manifest
# ==============================================================================
# Este manifiesto clasifica las habilidades de Agent OS para su instalación
# modular y selectiva en proyectos destino (T-076).
#
# Scopes:
#   - universal: Habilidades agnósticas de stack e infra. Se instalan siempre en --minimal.
#   - stack:     Habilidades especializadas en un stack tecnológico concreto (ej. Next.js).
#   - infra:     Habilidades vinculadas a proveedores de infraestructura específicos (Coolify, Infisical, SSH).
# ==============================================================================
"""

def dump_yaml(data):
    return HEADER + "\n" + yaml.dump(data, sort_keys=False, allow_unicode=True, default_flow_style=False)

new_yaml_str = dump_yaml(new_manifest)

if mode == "json":
    total = len(scanned_skills)
    existing_cnt = len([k for k in scanned_skills if k in existing_skills])
    new_cnt = total - existing_cnt
    is_drift = False
    if os.path.isfile(manifest_path):
        current_str = open(manifest_path, "r", encoding="utf-8").read()
        curr_data = yaml.safe_load(current_str) or {}
        is_drift = (curr_data != new_manifest)
    else:
        is_drift = True
    print(json.dumps({
        "total_skills": total,
        "existing_skills": existing_cnt,
        "new_skills": new_cnt,
        "drift": is_drift,
        "status": "drift" if is_drift else "clean"
    }, indent=2))
    sys.exit(0)

elif mode == "check":
    if not os.path.isfile(manifest_path):
        print(f"❌ ERROR: skills-manifest.yaml no existe: {manifest_path}", file=sys.stderr)
        sys.exit(1)
    current_str = open(manifest_path, "r", encoding="utf-8").read()
    curr_data = yaml.safe_load(current_str) or {}
    if curr_data == new_manifest:
        print("✅ skills-manifest.yaml está sincronizado y al día (0 drift).", file=sys.stderr)
        sys.exit(0)
    else:
        print("⚠️  AVISO: Detectado drift en skills-manifest.yaml respecto a .agents/skills/.", file=sys.stderr)
        sys.exit(1)

elif mode == "apply":
    os.makedirs(os.path.dirname(manifest_path), exist_ok=True)
    with open(manifest_path, "w", encoding="utf-8") as f:
        f.write(new_yaml_str)
    print("✅ skills-manifest.yaml regenerado exitosamente.", file=sys.stderr)
    sys.exit(0)
' "$ROOT_DIR" "$MODE"
