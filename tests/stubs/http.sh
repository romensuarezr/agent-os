#!/usr/bin/env bash
# http stub - returns mock HTTP response for http://localhost:8080/health
#
# Usage: curl http://localhost:8080/health
# This stub is not used directly - tests use scripts directly with --check

if [[ "$*" == *"http://localhost:8080/health"* ]]; then
  echo "OK"
  exit 0
fi

echo "http command not recognized" >&2
exit 1
