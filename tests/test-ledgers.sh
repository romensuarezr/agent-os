#!/usr/bin/env bash
# test-ledgers.sh — T-298 criterio 9: ledgers fuera del árbol.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
R="$TMP/repo"; mkdir -p "$R/scripts/agent" "$R/docs/sprints" "$R/.agents/tasks" "$R/tests"
cp "$ROOT/scripts/agent/sprint-step.sh" "$R/scripts/agent/"
cp "$ROOT/scripts/agent/materialize-sprint.sh" "$R/scripts/agent/"
touch "$R/scripts/existe.sh" "$R/tests/test-ok.sh"
git -C "$R" init -q -b main; git -C "$R" config user.email t@t.t; git -C "$R" config user.name t
git -C "$R" add -A; git -C "$R" commit -qm base
cat > "$TMP/propuesta.json" <<'EOF'
{"sprint":{"number":99,"title":"fixture","regime":"Tarea a tarea (Clásico)"},
 "research":"# research",
 "tasks":[{"id":"T-901","title":"x","box":["scripts/existe.sh","tests/test-ok.sh"],
           "criteria":[{"text":"algo","test":"bash tests/test-ok.sh"}],"deps":[]}]}
EOF
(cd "$R" && bash scripts/agent/materialize-sprint.sh "$TMP/propuesta.json" --root "$R" >/dev/null)
[ -f "$R/.git/agent-os/sprint-ledger.jsonl" ] || { echo "FAIL ledger no está en git-common-dir"; exit 1; }
[ ! -e "$R/.agents/context/sprint-ledger.jsonl" ] || { echo "FAIL ledger dentro del árbol"; exit 1; }
echo "PASS materialize escribe ledger fuera del árbol"
git -C "$R" add -A; git -C "$R" commit -qm sprint
OUT="$(cd "$R" && bash scripts/agent/sprint-step.sh digest 2>&1 || true)"
[ -z "$(git -C "$R" status --porcelain)" ] || { echo "FAIL árbol sucio tras registrar: $(git -C "$R" status --porcelain)"; exit 1; }
echo "PASS registrar no ensucia el árbol"
grep -q '^\.agents/context/sprint-ledger\.jsonl$' "$ROOT/.gitignore" || { echo "FAIL .gitignore sin ledger"; exit 1; }
echo "PASS .gitignore cubre ledgers viejos"
echo "OK test-ledgers"
