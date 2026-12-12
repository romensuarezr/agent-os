#!/usr/bin/env bash
# infisical stub — CLI de Infisical (CLI local y servidor en producción).
# Usado para simular la ejecución real en T-270.
set -euo pipefail

if [[ "$1" == "--version" ]]; then
  echo "0.45.21"
  exit 0
fi

if [[ "$1" == "run" && "$2" == "bash scripts/ops/coolify.sh list" ]]; then
  cat <<'EOF'
INFISICAL CLI v0.45.14 installed at /home/romen/orca/workspaces/agent-os/multi-agent/.local/bin/infisical
EOF
  exit 0
fi

if [[ "$1" == "run" && "$2" == "bash scripts/ops/coolify.sh get <uuid>" ]]; then
  echo "Running Infisical API..."
  # Simulated response
  exit 0
fi

echo "infisical command not recognized" >&2
exit 1
