#!/usr/bin/env bash
# stack-update.sh — dispatcher por clase de adaptador.
# Subcomandos: coolify-service, docker-service, local-package
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<'EOF'
Uso: bash scripts/ops/stack-update.sh <subcommand> [opciones]

Subcomandos:
  coolify-service   Adaptador para servicios gestionados por Coolify
  docker-service    Adaptador para servicios con docker compose propio
  local-package     Adaptador para paquetes locales (npm/apt)

Opciones comunes (validadas por cada adaptador):
  --check           Solo lectura: evalúa precondiciones y emite JSON
  --apply           Aplica actualización (requiere --target y --confirm)
  --json            Fuerza salida JSON
  --rollback        Restaura el estado previo
EOF
}

if [[ $# -lt 1 ]]; then
  usage; exit 2
fi

class="$1"
shift

case "$class" in
  coolify-service) exec bash "$SCRIPT_DIR/stack-update-coolify.sh" "$@" ;;
  docker-service) exec bash "$SCRIPT_DIR/stack-update-docker.sh" "$@" ;;
  local-package) exec bash "$SCRIPT_DIR/stack-update-local.sh" "$@" ;;
  -h|--help) usage; exit 0 ;;
  *) echo "Subcomando desconocido: $class" >&2; usage >&2; exit 2 ;;
esac
