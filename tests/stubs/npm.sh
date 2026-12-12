#!/usr/bin/env bash
# npm stub - returns version for npm --version, package list for npm list, etc.

if [[ "$1" == "--version" ]]; then
  echo "10.8.2"
  exit 0
fi

if [[ "$1" == "list" ]]; then
  echo "infisical@0.45.14"
  exit 0
fi

if [[ "$1" == "view" ]]; then
  echo "0.45.21"
  exit 0
fi

echo "npm command not recognized" >&2
exit 1