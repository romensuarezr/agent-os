#!/usr/bin/env bash
# git-branch-audit.sh — Auditoría de ramas (100% solo lectura, NUNCA borra)
# Uso: bash scripts/agent/git-branch-audit.sh [--base <rama>] [--stale-days <N>] [--json] [--help]
#
# Clasifica ramas locales y remotas excluyendo HEAD y base:
#   MERGED      — ya ancestro de base (git merge-base --is-ancestor)
#   GONE        — tracking [gone]
#   STALE       — > stale-days sin commits únicos frente a base
#   STALE-WORK  — > stale-days CON commits únicos (cuenta cuántos)
#   ACTIVE      — < stale-days con commits únicos o con worktree asociado
#
# Imprime tabla legible o JSON con --json

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

BASE_BRANCH=""
STALE_DAYS=15
OUTPUT_JSON=false
SHOW_HELP=false

for arg in "$@"; do
  case "$arg" in
    --base)
      shift
      BASE_BRANCH="${1:-}"
      shift || true
      ;;
    --stale-days)
      shift
      STALE_DAYS="${1:-15}"
      shift || true
      ;;
    --json)
      OUTPUT_JSON=true
      shift
      ;;
    -h|--help)
      SHOW_HELP=true
      shift
      ;;
    *)
      # Ignorar argumentos desconocidos silenciosamente
      shift || true
      ;;
  esac
done

if [ "$SHOW_HELP" = true ]; then
  cat <<'EOF'
git-branch-audit.sh — Auditoría de ramas (100% solo lectura)

Uso:
  bash scripts/agent/git-branch-audit.sh [--base <rama>] [--stale-days <N>] [--json] [--help]

Flags:
  --base <rama>       Rama base para comparar (default: origin/main o main)
  --stale-days <N>    Días sin commits únicos para considerar STALE (default: 15)
  --json              Salida en formato JSON
  -h, --help          Muestra esta ayuda

Categorías:
  MERGED      — Rama ya fusionada (ancestro de base)
  GONE        — Rama remota tracking [gone]
  STALE       — > stale-days sin commits únicos frente a base
  STALE-WORK  — > stale-days CON commits únicos (cuenta cuántos)
  ACTIVE      — < stale-days con commits únicos o con worktree asociado

Ejemplos:
  bash scripts/agent/git-branch-audit.sh
  bash scripts/agent/git-branch-audit.sh --base main --stale-days 30 --json
EOF
  exit 0
fi

ROOT="$(git rev-parse --show-toplevel)"

# Determinar rama base
if [ -z "$BASE_BRANCH" ]; then
  if git -C "$ROOT" show-ref --verify --quiet "refs/remotes/origin/main"; then
    BASE_BRANCH="origin/main"
  elif git -C "$ROOT" show-ref --verify --quiet "refs/heads/main"; then
    BASE_BRANCH="main"
  else
    BASE_BRANCH=$(git -C "$ROOT" symbolic-ref --short HEAD 2>/dev/null || echo "main")
  fi
fi

# Validar que la base existe
if ! git -C "$ROOT" rev-parse --verify "$BASE_BRANCH" >/dev/null 2>&1; then
  echo "❌ ERROR: Rama base '$BASE_BRANCH' no existe" >&2
  exit 1
fi

# Obtener fecha límite para stale
STALE_CUTOFF=$(date -d "-${STALE_DAYS} days" +%s 2>/dev/null || date -v-${STALE_DAYS}d +%s 2>/dev/null)

# Obtener worktrees activos
WORKTREE_BRANCHES=()
while IFS= read -r line; do
  if [[ "$line" =~ ^worktree[[:space:]]+ ]]; then
    wt_path="${line#worktree }"
    wt_branch=$(git -C "$wt_path" branch --show-current 2>/dev/null || true)
    [ -n "$wt_branch" ] && WORKTREE_BRANCHES+=("$wt_branch")
  fi
done < <(git -C "$ROOT" worktree list --porcelain 2>/dev/null)

# Función para verificar si una rama tiene worktree
has_worktree() {
  local branch="$1"
  for wt in "${WORKTREE_BRANCHES[@]}"; do
    [ "$wt" = "$branch" ] && return 0
  done
  return 1
}

# Array para resultados JSON
JSON_BRANCHES=()

# Función para añadir resultado
add_result() {
  local name="$1"
  local category="$2"
  local unique_commits="$3"
  local has_wt="$4"
  local action="$5"

  if [ "$OUTPUT_JSON" = true ]; then
    JSON_BRANCHES+=("{\"name\":\"$name\",\"category\":\"$category\",\"unique_commits\":$unique_commits,\"worktree\":$has_wt,\"suggested_action\":\"$action\"}")
  else
    printf "%-40s | %-12s | %2d | %-8s | %s\n" "$name" "$category" "$unique_commits" "$has_wt" "$action"
  fi
}

# Imprimir cabecera si no JSON
if [ "$OUTPUT_JSON" = false ]; then
  printf "%-40s | %-12s | %2s | %-8s | %s\n" "Rama" "Categoría" "C." "Worktree" "Acción_sugerida"
  printf -- "$(printf '%*s' 120 | tr ' ' '-')\n"
fi

# Procesar ramas locales
while IFS= read -r branch; do
  [ -z "$branch" ] && continue
  [ "$branch" = "$(git -C "$ROOT" symbolic-ref --short HEAD 2>/dev/null)" ] && continue
  [ "$branch" = "$BASE_BRANCH" ] && continue
  [ "$branch" = "HEAD" ] && continue

  # Verificar si está merged (es ancestro de base)
  if git -C "$ROOT" merge-base --is-ancestor "$branch" "$BASE_BRANCH" 2>/dev/null; then
    add_result "$branch" "MERGED" 0 "$(has_worktree "$branch" && echo true || echo false)" "git branch -d $branch"
    continue
  fi

  # Contar commits únicos frente a base
  unique_count=$(git -C "$ROOT" rev-list --count "$BASE_BRANCH".."$branch" 2>/dev/null || echo 0)

  # Obtener fecha del último commit
  last_commit_date=$(git -C "$ROOT" log -1 --format=%ct "$branch" 2>/dev/null || echo 0)
  days_since=$(( ( $(date +%s) - last_commit_date ) / 86400 ))

  wt_flag=$(has_worktree "$branch" && echo true || echo false)

  if [ "$unique_count" -eq 0 ]; then
    # Sin commits únicos, pero no merged (raro, pero posible)
    add_result "$branch" "STALE" 0 "$wt_flag" "git branch -d $branch"
  elif [ "$last_commit_date" -lt "$STALE_CUTOFF" ]; then
    if [ "$unique_count" -gt 0 ]; then
      add_result "$branch" "STALE-WORK" "$unique_count" "$wt_flag" "Revisar: $unique_count commits únicos, >${STALE_DAYS}d sin actividad"
    else
      add_result "$branch" "STALE" 0 "$wt_flag" "git branch -d $branch"
    fi
  else
    add_result "$branch" "ACTIVE" "$unique_count" "$wt_flag" "Mantener"
  fi
done < <(git -C "$ROOT" branch --format='%(refname:short)' 2>/dev/null)

# Procesar ramas remotas (tracking)
while IFS= read -r line; do
  [ -z "$line" ] && continue

  # Formato: <local> <remote> <upstream>
  remote_branch=$(echo "$line" | awk '{print $3}' | sed 's/.*\///')

  # Skip HEAD
  [ "$remote_branch" = "HEAD" ] && continue
  [ "$remote_branch" = "$(basename "$BASE_BRANCH")" ] && continue

  # Verificar si el upstream está [gone]
  upstream=$(echo "$line" | awk '{print $3}')
  if [[ "$upstream" == *"[gone]"* ]]; then
    add_result "$remote_branch (remota)" "GONE" 0 false "git push origin --delete $remote_branch"
    continue
  fi

  # Para remotas, verificar si tiene commits únicos respecto a base
  if git -C "$ROOT" rev-parse --verify "origin/$remote_branch" >/dev/null 2>&1; then
    if git -C "$ROOT" merge-base --is-ancestor "origin/$remote_branch" "$BASE_BRANCH" 2>/dev/null; then
      add_result "$remote_branch (remota)" "MERGED" 0 false "git push origin --delete $remote_branch"
      continue
    fi

    unique_count=$(git -C "$ROOT" rev-list --count "$BASE_BRANCH".."origin/$remote_branch" 2>/dev/null || echo 0)
    last_commit_date=$(git -C "$ROOT" log -1 --format=%ct "origin/$remote_branch" 2>/dev/null || echo 0)

    wt_flag=$(has_worktree "$remote_branch" && echo true || echo false)

    if [ "$last_commit_date" -lt "$STALE_CUTOFF" ]; then
      if [ "$unique_count" -gt 0 ]; then
        add_result "$remote_branch (remota)" "STALE-WORK" "$unique_count" "$wt_flag" "Revisar: $unique_count commits únicos, >${STALE_DAYS}d sin actividad"
      else
        add_result "$remote_branch (remota)" "STALE" 0 "$wt_flag" "git push origin --delete $remote_branch"
      fi
    else
      add_result "$remote_branch (remota)" "ACTIVE" "$unique_count" "$wt_flag" "Mantener"
    fi
  fi
done < <(git -C "$ROOT" for-each-ref --format='x y origin/%(refname:lstrip=3)' refs/remotes/origin 2>/dev/null | grep -v '^$')

# Output JSON si solicitado
if [ "$OUTPUT_JSON" = true ]; then
  echo "{\"base\":\"$BASE_BRANCH\",\"stale_days\":$STALE_DAYS,\"branches\":[$(IFS=,; echo "${JSON_BRANCHES[*]}")]}"
fi