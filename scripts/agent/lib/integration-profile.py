#!/usr/bin/env python3
"""
scripts/agent/lib/integration-profile.py — Resolvedor determinista de perfiles de integración por satélite.

Uso:
  python3 scripts/agent/lib/integration-profile.py --repo <dir> [--satellites-file <ruta>] \
    [--source-branch <rama>] [--profile <p>] --json

Busca satellites.yaml en orden: --satellites-file, $REPO/.agents/config/satellites.yaml,
$AGENT_OS_PATH/.agents/config/satellites.yaml.

Salida JSON a stdout (logs a stderr):
{
  "profile": "pr-main" | "direct" | "staging-gate" | "release",
  "target_branch": "main",
  "staging_branch": "staging" | "",
  "merge": "pr" | "direct",
  "strategy": "ff-only" | "squash" | "merge-commit",
  "gates": ["ci", "verify-goal", "decision-gate"],
  "effective_target": "main" | "staging",
  "requires_decision_gate": bool,
  "has_declared_profile": bool,
  "source_branch": "..."
}
"""

import argparse
import json
import os
import sys

try:
    import yaml
except ImportError:  # pragma: no cover
    yaml = None

VALID_PROFILES = ["direct", "pr-main", "staging-gate", "release"]


def canonical_defaults(profile):
    defaults = {
        "direct": {
            "target_branch": "main",
            "staging_branch": "",
            "merge": "direct",
            "strategy": "ff-only",
            "gates": ["verify-goal"],
        },
        "pr-main": {
            "target_branch": "main",
            "staging_branch": "",
            "merge": "pr",
            "strategy": "squash",
            "gates": ["ci", "verify-goal", "decision-gate"],
        },
        "staging-gate": {
            "target_branch": "main",
            "staging_branch": "staging",
            "merge": "pr",
            "strategy": "squash",
            "gates": ["ci", "verify-goal", "decision-gate"],
        },
        "release": {
            "target_branch": "main",
            "staging_branch": "",
            "merge": "pr",
            "strategy": "merge-commit",
            "gates": ["ci", "verify-goal", "decision-gate"],
        },
    }
    return dict(defaults.get(profile, defaults["pr-main"]))


def find_satellites_file(repo_dir, satellites_file):
    candidates = []
    if satellites_file:
        candidates.append(os.path.expanduser(satellites_file))
    candidates.append(os.path.join(repo_dir, ".agents", "config", "satellites.yaml"))
    agent_os_path = os.environ.get("AGENT_OS_PATH", "")
    if agent_os_path:
        candidates.append(os.path.join(os.path.expanduser(agent_os_path),
                                       ".agents", "config", "satellites.yaml"))
    for cand in candidates:
        path = os.path.abspath(cand)
        if os.path.isfile(path):
            return path
    return None


def find_entry(data, repo_dir):
    if not isinstance(data, dict):
        return None
    satellites = data.get("satellites") or {}
    if not isinstance(satellites, dict):
        return None
    basename = os.path.basename(repo_dir.rstrip("/"))
    if basename in satellites:
        return satellites[basename] or {}
    resolved = os.path.normpath(repo_dir)
    for entry in satellites.values():
        if not isinstance(entry, dict):
            continue
        entry_path = os.path.normpath(os.path.expanduser(entry.get("path", "") or ""))
        if entry_path and entry_path == resolved:
            return entry
        if entry_path and os.path.basename(entry_path) == basename:
            return entry
    return None


def main():
    parser = argparse.ArgumentParser(
        description="Resolvedor determinista de perfiles de integración por satélite")
    parser.add_argument("--repo", required=True, help="Directorio del repositorio")
    parser.add_argument("--satellites-file", help="Ruta al fichero satellites.yaml")
    parser.add_argument("--source-branch", help="Rama origen (para staging-gate)")
    parser.add_argument("--profile", help="Perfil forzado (direct | pr-main | staging-gate | release)")
    parser.add_argument("--json", action="store_true", help="Salida JSON a stdout")
    args = parser.parse_args()

    repo_dir = os.path.abspath(os.path.expanduser(args.repo))
    forced = args.profile if args.profile in VALID_PROFILES else None
    sat_path = find_satellites_file(repo_dir, args.satellites_file)

    data = None
    if sat_path and yaml is not None:
        try:
            with open(sat_path, "r", encoding="utf-8") as fh:
                data = yaml.safe_load(fh)
        except Exception:
            data = None

    entry = find_entry(data, repo_dir) if data else None

    has_declared = False
    defaults = canonical_defaults("pr-main")

    if forced:
        defaults = canonical_defaults(forced)
        resolved = forced
        has_declared = True
        # Si hay entrada declarada con overrides y el perfil forzado coincide, se respetan.
        if entry and isinstance(entry.get("integration"), dict):
            if entry["integration"].get("profile", forced) == forced:
                for k in list(defaults.keys()):
                    if k in entry["integration"]:
                        defaults[k] = entry["integration"][k]
    elif entry is not None:
        # Satélite declarado: con o sin bloque integration, el default es pr-main.
        has_declared = True
        integration = entry.get("integration") if isinstance(entry, dict) else None
        if isinstance(integration, dict):
            resolved = integration.get("profile") or "pr-main"
            if resolved not in VALID_PROFILES:
                resolved = "pr-main"
            defaults = canonical_defaults(resolved)
            for k in list(defaults.keys()):
                if k in integration:
                    defaults[k] = integration[k]
        else:
            resolved = "pr-main"
            defaults = canonical_defaults(resolved)
    else:
        # Sin satellites.yaml para este repo: compatibilidad histórica.
        resolved = "pr-main"
        defaults = canonical_defaults(resolved)
        has_declared = False

    target_branch = defaults.get("target_branch") or "main"
    staging_branch = defaults.get("staging_branch") or ""
    if resolved == "staging-gate" and not staging_branch:
        staging_branch = "staging"

    effective_target = target_branch
    requires_gate = False
    if resolved == "staging-gate" and args.source_branch:
        if args.source_branch == staging_branch:
            effective_target, requires_gate = target_branch, True
        else:
            effective_target, requires_gate = staging_branch, False

    result = {
        "profile": resolved,
        "target_branch": target_branch,
        "staging_branch": staging_branch,
        "merge": defaults.get("merge", "pr"),
        "strategy": defaults.get("strategy", "squash"),
        "gates": defaults.get("gates", ["ci", "verify-goal", "decision-gate"]),
        "effective_target": effective_target,
        "requires_decision_gate": requires_gate,
        "has_declared_profile": has_declared,
    }
    if args.source_branch:
        result["source_branch"] = args.source_branch

    if args.json:
        print(json.dumps(result, indent=2))
    else:
        print(f"Perfil: {result['profile']}")
        print(f"  target_branch: {result['target_branch']}")
        print(f"  staging_branch: {result['staging_branch']}")
        print(f"  merge: {result['merge']}")
        print(f"  strategy: {result['strategy']}")
        print(f"  gates: {', '.join(str(g) for g in result['gates'])}")
        print(f"  effective_target: {result['effective_target']}")
        print(f"  requires_decision_gate: {str(result['requires_decision_gate']).lower()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
