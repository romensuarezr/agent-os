#!/usr/bin/env bash
set -uo pipefail
grep -q "Prueba de foco" .agents/rules/global/mvp-focus-redirect.md && grep -q "idea-inbox" .agents/rules/global/mvp-focus-redirect.md && echo "PASS=1 FAIL=0" || { echo "PASS=0 FAIL=1"; exit 1; }
