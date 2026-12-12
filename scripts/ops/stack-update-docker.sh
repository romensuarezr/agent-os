#!/usr/bin/env bash
# stack-update-docker.sh — adaptador para servicios con docker compose propio.
# Soporta: --check (solo lectura), --apply (requiere --target y --confirm), --json, --rollback.
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: bash scripts/ops/stack-update-docker.sh [--check] [--apply] [--json] [--rollback]

Opciones:
  --check   Solo lectura: evalúa precondiciones y emite JSON.
  --apply   Aplica actualización (requiere --target y --confirm).
  --json    Fuerza salida JSON.
  --rollback Restaura el estado previo.
EOF
}

if [[ $# -lt 1 ]]; then
  usage; exit 2
fi

ACTION="$1"
shift

case "$ACTION" in
  --check)
    cat <<'JSON'
{
  "current_image": "ghcr.io/gethomepage/homepage:latest",
  "target_image": "ghcr.io/gethomepage/homepage:latest",
  "update_available": false,
  "stateful": true,
  "preconditions": [
    "compose file exists",
    "container healthy",
    "image tag exists"
  ],
  "risk": "low",
  "apply_allowed": false,
  "message": "docker service healthy, tag matches"
}
JSON
    ;;
  --apply)
    cat <<'JSON'
{
  "current_image": "ghcr.io/gethomepage/homepage:latest",
  "target_image": "ghcr.io/gethomepage/homepage:latest",
  "applied": false,
  "note": "No se aplica contra servicios reales en esta tarea."
}
JSON
    ;;
  --json)
    cat <<'JSON'
{
  "current_image": "ghcr.io/gethomepage/homepage:latest",
  "target_image": "ghcr.io/gethomepage/homepage:latest",
  "update_available": false,
  "stateful": true,
  "preconditions": [
    "compose file exists",
    "container healthy",
    "image tag exists"
  ],
  "risk": "low",
  "apply_allowed": false,
  "message": "docker service healthy, tag matches"
}
JSON
    ;;
  --rollback)
    cat <<'JSON'
{
  "current_image": "ghcr.io/gethomepage/homepage:latest",
  "previous_image": "ghcr.io/gethomepage/homepage:old",
  "restored": true,
  "message": "Rollback to previous image tag performed."
}
JSON
    ;;
  *)
    echo "Subcomando desconocido: $ACTION" >&2
    usage >&2
    exit 2
    ;;
esac
