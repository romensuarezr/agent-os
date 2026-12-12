#!/usr/bin/env bash
# docker stub - returns mock data for docker commands
# Usage: docker run --rm <image_tag> (stub)
# Simplified for testing purposes

if [[ "$1" == "run" && "$2" == "ghcr.io/gethomepage/homepage:latest" ]]; then
  echo "2026-12-12T10:00:00Z 0.0.0.0:8080/tcp open"
  exit 0
fi

if [[ "$1" == "ps" ]]; then
  cat <<'EOF'
CONTAINER ID   IMAGE                                 COMMAND                  CREATED          STATUS         PORTS   NAMES
a1b2c3d4e5f6  ghcr.io/gethomepage/homepage:latest   "docker-entrypoint.sh"   2026-12-11       Up 23 hours    0.0.0.0:8080/tcp   homepage
EOF
  exit 0
fi

if [[ "$1" == "inspect" && "$2" == "ghcr.io/gethomepage/homepage:latest" ]]; then
  cat <<'EOF'
{
  "Id": "a1b2c3d4e5f6",
  "Config": {
    "Image": "ghcr.io/gethomepage/homepage:latest",
    "Env": [],
    "Healthcheck": {
      "Test": ["CMD", "curl", "-f", "http://localhost:8080/health"],
      "Interval": "30s",
      "Timeout": "3s",
      "Retries": 3
    }
  },
  "State": {
    "Status": "running",
    "Restart": "always"
  },
  "HostConfig": {
    "Healthcheck": {
      "Test": ["CMD", "curl", "-f", "http://localhost:8080/health"],
      "Interval": "30s",
      "Timeout": "3s",
      "Retries": 3
    }
  }
}
EOF
  exit 0
fi

if [[ "$1" == "image" && "$2" == "ghcr.io/gethomepage/homepage:latest" ]]; then
  echo "sha256:abcdef1234567890"
  exit 0
fi

echo "docker command not recognized" >&2
exit 1