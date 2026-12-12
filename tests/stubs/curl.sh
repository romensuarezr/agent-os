#!/usr/bin/env bash
# curl stub

if [[ "$*" == *"http://localhost:8080/health"* ]]; then
  echo "200 OK"
  cat <<'EOF'
{
  "status": "healthy",
  "timestamp": "2026-12-12T10:00:00Z"
}
EOF
  exit 0
fi

# Default: return empty for now
echo "curl command not recognized" >&2
exit 1
