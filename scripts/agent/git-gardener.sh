#!/usr/bin/env bash
# ==============================================================================
# git-gardener.sh — Propone borrado de ramas mergeadas y estancadas
# ==============================================================================
# Uso:
#   bash scripts/agent/git-gardener.sh [--dry-run] [--json] [--force]
# 
# Opciones:
#   --dry-run   Solo muestra qué ramas se borrarían, sin ejecutar.
#   --json      Emite JSON estricto en stdout.
#   --force     Ejecuta el borrado realmente (requiere confirmación).
#   -h, --help  Muestra esta ayuda.
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

DRY_RUN=true
JSON_MODE=false
FORCE=false

for arg in "$@"; do
  case "$arg" in
    --dry-run)   DRY_RUN=true ;;
    --json)      JSON_MODE=true ;;
    --force)     FORCE=true ;;
    -h|--help)
      echo "Uso: bash scripts/agent/git-gardener.sh [--dry-run] [--json] [--force]"
      echo "  --dry-run   Solo muestra ramas a borrar (por defecto)"
      echo "  --json      Emite JSON en stdout"
      echo "  --force     Ejecuta borrado real (requiere confirmación)"
      exit 0
      ;;
  esac
done

# Obtener ramas mergeadas a main
MERGED_BRANCHES=()
while IFS= read -r branch; do
  [ -n "$branch" ] && MERGED_BRANCHES+=("$branch")
done < <(git branch --merged main 2>/dev/null | grep -v "^\*" | grep -v "main$" | sed 's/^[[:space:]]*//' || true)

# Filtrar ramas de trabajo (feat/, fix/, etc.) - no borrar main, develop, etc.
BRANCHES_TO_DELETE=()
for branch in "${MERGED_BRANCHES[@]}"; do
  if [[ "$branch" =~ ^(feat|fix|chore|refactor|docs|test|hotfix|release)/ ]]; then
    BRANCHES_TO_DELETE+=("$branch")
  fi
done

# También buscar ramas estancadas (sin commits en 30 días)
STALE_BRANCHES=()
if [ "$DRY_RUN" = false ] && [ "$FORCE" = true ]; then
  # En modo real, también buscar ramas estancadas
  while IFS= read -r branch; do
    [ -n "$branch" ] && STALE_BRANCHES+=("$branch")
  done < <(git for-each-ref --format='%(refname:short) %(committerdate:unix)' refs/heads/ 2>/dev/null | \
    awk -v now="$(date +%s)" '$2 < now - 2592000 {print $1}' | \
    grep -v "main$" | grep -v "develop$" || true)
fi

ALL_TO_DELETE=("${BRANCHES_TO_DELETE[@]}" "${STALE_BRANCHES[@]}")

# Eliminar duplicados
if [ ${#ALL_TO_DELETE[@]} -gt 0 ]; then
  IFS=$'\n' ALL_TO_DELETE=($(sort -u <<<"${ALL_TO_DELETE[*]}"))
  unset IFS
fi

# Emitir resultado
if [ "$JSON_MODE" = true ]; then
  printf '{"branches_to_delete":['
  first=true
  for branch in "${ALL_TO_DELETE[@]}"; do
    [ "$first" = true ] && first=false || printf ','
    printf '"%s"' "$branch"
  done
  printf '],"dry_run":%s,"count":%d}\n' "$DRY_RUN" "${#ALL_TO_DELETE[@]}"
else
  if [ ${#ALL_TO_DELETE[@]} -eq 0 ]; then
    echo "✅ No hay ramas mergeadas para limpiar."
  else
    echo "🌿 Ramas candidatas a borrar (mergeadas en main):"
    for branch in "${ALL_TO_DELETE[@]}"; do
      echo "  - $branch"
    done
    if [ "$DRY_RUN" = true ]; then
      echo "ℹ️  Modo dry-run: usa --force para borrar realmente."
    fi
  fi
fi

# Ejecutar borrado si --force
if [ "$FORCE" = true ] && [ "$DRY_RUN" = false ] && [ ${#ALL_TO_DELETE[@]} -gt 0 ]; then
  if [ -t 0 ]; then
    echo -n "¿Confirmar borrado de ${#ALL_TO_DELETE[@]} ramas? [y/N] "
    read -r confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
      echo "❌ Cancelado por usuario."
      exit 1
    fi
  fi
  for branch in "${ALL_TO_DELETE[@]}"; do
    git branch -d "$branch" 2>/dev/null || git branch -D "$branch" 2>/dev/null
    echo "🗑️  Borrada: $branch"
  done
fi

exit 0
