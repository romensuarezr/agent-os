#!/usr/bin/env bash
# tests/test-release-notes.sh — T-293
set -uo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=scripts/agent/lib/release-notes.sh
source "$ROOT_DIR/scripts/agent/lib/release-notes.sh"
PASS=0; FAIL=0
ok() { echo "  [PASS] $1"; PASS=$((PASS+1)); }
ko() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
git init -q -b main "$TMP/r"; cd "$TMP/r"
git config user.email t@t; git config user.name t
echo a > a; git add a; git commit -qm "feat: uno"

# T1: sin tag previo el rango aborta
if release_range "$TMP/r" >/dev/null 2>&1; then ko "T1 rango sin tag debería abortar"; else ok "T1 sin tag previo aborta"; fi

# T2: con tag el rango es tag..HEAD
git tag v1.0.0; echo b > b; git add b; git commit -qm "fix: dos"
[ "$(release_range "$TMP/r")" = "v1.0.0..HEAD" ] && ok "T2 rango validado" || ko "T2"

# T3: deduplicación por asunto normalizado
OUT=$(printf 'aaa feat: Uno\nbbb feat: uno\nccc fix: dos\n' | release_dedup_subjects | wc -l)
[ "$OUT" -eq 2 ] && ok "T3 deduplica asuntos gemelos" || ko "T3 out=$OUT"

# T4: target exige HEAD pusheado en origin/main
if release_target_sha "$TMP/r" >/dev/null 2>&1; then ko "T4 sin origin/main debería abortar"; else ok "T4 sin push aborta"; fi
git update-ref refs/remotes/origin/main HEAD
[ "$(release_target_sha "$TMP/r")" = "$(git rev-parse HEAD)" ] && ok "T4b target = SHA origin/main" || ko "T4b"

echo "  PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
