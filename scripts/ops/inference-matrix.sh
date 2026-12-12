#!/usr/bin/env bash
# Matriz E2E de inferencia (Sprint 51) — patrón skill infisical-secrets.
#
# Uso:
#   bash scripts/ops/inference-matrix.sh [--layers direct,freellmapi,omniroute,ollama,clients]
#        [--targets .agents/config/inference-targets.yaml] [--timeout 60] [--fallback]
#        [--dry-run] [-o informe.json] [--md-out informe.md] [--no-infisical]
#
# Auth (skill infisical-secrets): Universal Auth en 2 pasos, NUNCA login
# interactivo ni `export` con eval. Este wrapper:
#   1) resuelve el dominio desde .agents/config/fleet.yaml (o INFISICAL_API_URL),
#   2) canjea INFISICAL_TOKEN en memoria (infisical login --method=universal-auth),
#   3) ejecuta el orquestador con `infisical run --path=/shared --env=dev`.
# Requiere INFISICAL_CLIENT_ID / INFISICAL_CLIENT_SECRET / INFISICAL_PROJECT_ID.
# Exit: 0 ok | 2 con-fallos | 3 abort (preflight/auth/429-retry-after/snapshot/limpieza)
set -euo pipefail
cd "$(cd "$(dirname "$0")/../.." && pwd)"

ARGS=(); USE_INFISICAL=1; DRY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-infisical) USE_INFISICAL=0; shift ;;
    --dry-run) DRY=1; ARGS+=("$1"); shift ;;
    -o|--out) ARGS+=("--out" "$2"); shift 2 ;;
    *) ARGS+=("$1"); shift ;;
  esac
done

domain_from_fleet() {
  python3 - <<'PY' 2>/dev/null || true
import os
cands = [os.path.join(os.getcwd(), ".agents/config/fleet.yaml"),
         os.path.expanduser("~/.agents/config/fleet.yaml")]
for p in cands:
    if os.path.exists(p):
        try:
            import yaml
            d = yaml.safe_load(open(p)) or {}
            for n in (d.get("nodes") or {}).values():
                s = (n.get("services") or {}).get("infisical") or {}
                u = s.get("endpoint") or s.get("url")
                if u: print(u); raise SystemExit
        except SystemExit: raise
        except Exception: continue
PY
}

if [[ "$USE_INFISICAL" -eq 1 ]]; then
  for v in INFISICAL_CLIENT_ID INFISICAL_CLIENT_SECRET INFISICAL_PROJECT_ID; do
    if [[ -z "${!v:-}" ]]; then echo "ABORT: falta $v en el entorno" >&2; exit 3; fi
  done
  DOMAIN="${INFISICAL_DOMAIN:-$(domain_from_fleet)}"
  [[ -z "$DOMAIN" ]] && DOMAIN="${INFISICAL_API_URL:-}"
  if [[ -z "$DOMAIN" ]]; then
    echo "ABORT: no se pudo resolver el dominio de Infisical (INFISICAL_DOMAIN/fleet.yaml/INFISICAL_API_URL)" >&2
    exit 3
  fi
  TOKEN="$(infisical login --domain="$DOMAIN" --method=universal-auth \
    --client-id="${INFISICAL_CLIENT_ID}" --client-secret="${INFISICAL_CLIENT_SECRET}" \
    --plain 2>/dev/null | grep -Eo 'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+' | head -1 || true)"
  if [[ -z "$TOKEN" ]]; then
    echo "ABORT: Universal Auth falló contra $DOMAIN (revisar fleet.yaml/INFISICAL_API_URL)" >&2
    exit 3
  fi
  if [[ "$DRY" -eq 1 ]]; then
    # Dry-run/preflight también bajo infisical run (sin red de probes).
    infisical run --token="$TOKEN" --domain="$DOMAIN" --projectId="${INFISICAL_PROJECT_ID}" \
      --env=dev --path="/shared" -- python3 scripts/ops/inference-matrix.py "${ARGS[@]}"
  else
    infisical run --token="$TOKEN" --domain="$DOMAIN" --projectId="${INFISICAL_PROJECT_ID}" \
      --env=dev --path="/shared" -- python3 scripts/ops/inference-matrix.py "${ARGS[@]}"
  fi
else
  python3 scripts/ops/inference-matrix.py "${ARGS[@]}"
fi
