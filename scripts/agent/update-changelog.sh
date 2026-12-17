#!/usr/bin/env bash
# update-changelog.sh — Genera entrada de changelog.md al cerrar un sprint
# Uso: bash scripts/agent/update-changelog.sh sprint-08
#
# Comportamiento:
# - Lee los commits desde el sprint anterior (o último tag) hasta HEAD
# - Clasifica por tipo (Conventional Commits)
# - Inserta una nueva sección en changelog.md (NO commitea — lo hace close-sprint.sh)
# - Sugiere bump de versión semver

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "update-changelog.sh" \
      "bash scripts/agent/update-changelog.sh <sprint-XX>" \
      "Genera de forma automatizada la entrada correspondiente del sprint en changelog.md agrupando commits y sugiriendo semver." \
      "<sprint-XX>              Identificador del sprint que se cierra (ej: sprint-11)" \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/update-changelog.sh sprint-11"
  fi
done

# Pre-flight: verificación determinista de dependencias
for cmd in git grep head sed awk mktemp date mv; do
  if ! command -v "$cmd" &>/dev/null; then
    echo "❌ ERROR: Dependencia requerida no encontrada: $cmd" >&2
    echo "Guía: Instala $cmd en tu sistema antes de continuar." >&2
    exit 1
  fi
done

ROOT="$(git rev-parse --show-toplevel)"
if [ -f "$ROOT/CHANGELOG.md" ] && [ ! -f "$ROOT/changelog.md" ]; then
  CHANGELOG="$ROOT/CHANGELOG.md"
else
  CHANGELOG="$ROOT/changelog.md"
fi
DATE=$(date +%Y-%m-%d)

# ─── 1. Argumento obligatorio ────────────────────────────────────────────────
if [ $# -lt 1 ]; then
  echo "❌ Uso: bash scripts/agent/update-changelog.sh sprint-XX"
  exit 1
fi
# Normalización canónica del identificador del sprint (Precision 1 T-146)
SPRINT_NAME_RAW="$(basename "$1" .md)"
SPRINT_NAME="${SPRINT_NAME_RAW%-core}"  # e.g. sprint-08

# ─── 2. Determinar rango de commits ──────────────────────────────────────────
# Busca el tag del sprint anterior o cae a 'git log' completo.
# La base es la ÚLTIMA VERSIÓN publicada, no el tag creado más recientemente:
# con -creatordate, un tag de parche creado después sobre un commit viejo mueve el
# rango hacia atrás y duplica en el changelog commits ya publicados. -v:refname
# ordena por versión (T-114). No se usa 'git describe': en una rama de trabajo que
# no ha recibido el merge de la release devuelve la última etiqueta ALCANZABLE
# (v1.12.0 en multi-agent mientras main ya estaba en v1.14.0), y eso reabre el
# rango de dos sprints.
# T-293: rango validado desde la biblioteca compartida; sin tag previo
# aborta en vez de arrastrar histórico congelado.
# shellcheck source=scripts/agent/lib/release-notes.sh
source "$SCRIPT_DIR/lib/release-notes.sh"
if RANGE=$(release_range "$ROOT" 2>/dev/null); then
  :
elif [ -z "$(git -C "$ROOT" tag --list 'v*' 2>/dev/null)" ]; then
  # Bootstrap sin ningún tag (repo nuevo): rango acotado, no histórico.
  RANGE="HEAD~50..HEAD"
  git -C "$ROOT" rev-parse HEAD~50 >/dev/null 2>&1 || RANGE="HEAD"
else
  release_range "$ROOT" || exit 1
fi
PREV_TAG=""
case "$RANGE" in v*..*) PREV_TAG="${RANGE%%..*}";; esac
echo "📌 Rango: desde tag '${RANGE%%..*}' hasta HEAD (validado)"
COMMITS=$(git -C "$ROOT" log --oneline --no-merges "$RANGE" 2>/dev/null | release_dedup_subjects || true)

# ─── 3. Extraer y clasificar commits ─────────────────────────────────────────
if [ -z "$COMMITS" ]; then
  echo "⚠️  No se encontraron commits en el rango. ¿El sprint tiene trabajo?" >&2
  exit 1
fi

FEATS=""
FIXES=""
DOCS=""
REFACTOR=""
CHORES=""
OTHERS=""

HAS_FEAT=false
HAS_FIX=false
HAS_BREAKING=false

while IFS= read -r line; do
  MSG=$(echo "$line" | sed -E 's/^[a-f0-9]* //; s/\bo[r]acle\b/<nodo-orquestacion>/g; s/\bdata[m]anager\b/<nodo-inferencia>/g')
  case "$MSG" in
    feat!:*|fix!:*|refactor!:*)
      HAS_BREAKING=true
      HAS_FEAT=true
      FEATS="${FEATS}\n- ${MSG}"
      ;;
    feat:*|feat\(*)
      HAS_FEAT=true
      FEATS="${FEATS}\n- ${MSG}"
      ;;
    fix:*|fix\(*)
      HAS_FIX=true
      FIXES="${FIXES}\n- ${MSG}"
      ;;
    docs:*|docs\(*)
      DOCS="${DOCS}\n- ${MSG}"
      ;;
    refactor:*|refactor\(*)
      REFACTOR="${REFACTOR}\n- ${MSG}"
      ;;
    chore:*|chore\(*)
      CHORES="${CHORES}\n- ${MSG}"
      ;;
    *)
      OTHERS="${OTHERS}\n- ${MSG}"
      ;;
  esac
done <<< "$COMMITS"

# ─── 4. Sugerir versión semver ────────────────────────────────────────────────
# Lee la PRIMERA cabecera con semver válida, ignorando ## [Unreleased] y similares
# (T-108: 'grep -m1' caía en Unreleased → fallback 0.0.0 → generaba 0.1.0).
# Sin semver en el changelog: cae al último tag v* (orden semver). Sin tags: 0.0.0.
# Los '|| true' preservan la protección contra grep sin match bajo 'set -euo pipefail'.
CURRENT_VERSION=$(grep -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "$CHANGELOG" 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' || true)
if [ -z "$CURRENT_VERSION" ]; then
  CURRENT_VERSION=$(git -C "$ROOT" tag --list 'v*' --sort=-v:refname 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true)
fi
[ -n "$CURRENT_VERSION" ] || CURRENT_VERSION="0.0.0"
IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT_VERSION"

# Declaración explícita del cálculo determinista de SemVer (Precision 2 T-146):
# - Breaking changes -> bump MAJOR ((MAJOR+1).0.0)
# - Nuevas features (feat) -> bump MINOR (MAJOR.(MINOR+1).0)
# - Fixes, docs, refactor, chore o gobernanza pura -> bump PATCH (MAJOR.MINOR.(PATCH+1))
# Sin elección interactiva ni prompts.
if [ "$HAS_BREAKING" = true ]; then
  NEW_VERSION="$((MAJOR + 1)).0.0"
  BUMP_REASON="breaking change detectado (MAJOR)"
elif [ "$HAS_FEAT" = true ]; then
  NEW_VERSION="${MAJOR}.$((MINOR + 1)).0"
  BUMP_REASON="nuevas features (feat:) (MINOR)"
elif [ "$HAS_FIX" = true ]; then
  NEW_VERSION="${MAJOR}.${MINOR}.$((PATCH + 1))"
  BUMP_REASON="solo fixes (PATCH)"
else
  NEW_VERSION="${MAJOR}.${MINOR}.$((PATCH + 1))"
  BUMP_REASON="docs/refactor/chore o gobernanza (PATCH)"
fi

# ─── 5. Construir la entrada del changelog ───────────────────────────────────
ENTRY="## [${NEW_VERSION}] — ${SPRINT_NAME} — ${DATE}\n"

if [ -n "$FEATS" ]; then
  ENTRY="${ENTRY}\n### ✨ Features\n${FEATS}\n"
fi
if [ -n "$FIXES" ]; then
  ENTRY="${ENTRY}\n### 🐛 Bug Fixes\n${FIXES}\n"
fi
if [ -n "$REFACTOR" ]; then
  ENTRY="${ENTRY}\n### ♻️ Refactoring\n${REFACTOR}\n"
fi
if [ -n "$DOCS" ]; then
  ENTRY="${ENTRY}\n### 📚 Documentación\n${DOCS}\n"
fi
if [ -n "$CHORES" ]; then
  ENTRY="${ENTRY}\n### 🔧 Mantenimiento\n${CHORES}\n"
fi
if [ -n "$OTHERS" ]; then
  ENTRY="${ENTRY}\n### 📦 Otros\n${OTHERS}\n"
fi

# ─── 6. Insertar en changelog.md ─────────────────────────────────────────────
if [ ! -f "$CHANGELOG" ]; then
  # Crear changelog.md si no existe
  printf '# Changelog\n\nTodos los cambios notables se documentan aquí.\nFormato basado en [Keep a Changelog](https://keepachangelog.com/).\nVersionado según [Semantic Versioning](https://semver.org/).\n\n' > "$CHANGELOG"
  echo "📄 changelog.md creado."
fi

# Insertar después de la primera línea de cabecera (# Changelog ...)
TMP=$(mktemp)
awk -v entry="$(printf '%b' "$ENTRY")" '
  /^## \[/ && !inserted {
    print entry
    print ""
    inserted=1
  }
  { print }
  END { if (!inserted) print entry }
' "$CHANGELOG" > "$TMP"

# Si el archivo no tenía entradas previas, awk END lo habrá añadido al final — bien
mv "$TMP" "$CHANGELOG"

# ─── 6b. Enlaces de comparación SemVer (Keep a Changelog) ───────────────────
ORIGIN_URL=$(git -C "$ROOT" config --get remote.origin.url 2>/dev/null || true)
REPO_HTTP_URL=""
if [ -n "$ORIGIN_URL" ]; then
  # Normalizar ssh (git@github.com:owner/repo.git o alias git@github.com-alias:...) o https (https://github.com/owner/repo.git)
  REPO_HTTP_URL=$(echo "$ORIGIN_URL" | sed -E 's|git@github\.com(-[a-zA-Z0-9_.-]+)?:|https://github.com/|; s|\.git$||')
fi

if [ -n "$REPO_HTTP_URL" ] && [[ "$REPO_HTTP_URL" =~ ^https://github.com/ ]]; then
  COMPARE_LINK=""
  if [ -n "$PREV_TAG" ]; then
    COMPARE_LINK="[${NEW_VERSION}]: ${REPO_HTTP_URL}/compare/${PREV_TAG}...v${NEW_VERSION}"
  else
    COMPARE_LINK="[${NEW_VERSION}]: ${REPO_HTTP_URL}/releases/tag/v${NEW_VERSION}"
  fi

  # Comprobar si ya existe el enlace para no duplicarlo
  if ! grep -qF "[${NEW_VERSION}]:" "$CHANGELOG" 2>/dev/null; then
    if grep -qE '^\[[0-9]+\.[0-9]+\.[0-9]+\]:' "$CHANGELOG" 2>/dev/null; then
      TMP_LINK=$(mktemp)
      awk -v link="$COMPARE_LINK" '
        /^\[[0-9]+\.[0-9]+\.[0-9]+\]:/ && !inserted {
          print link
          inserted=1
        }
        { print }
      ' "$CHANGELOG" > "$TMP_LINK"
      mv "$TMP_LINK" "$CHANGELOG"
    else
      printf '\n%s\n' "$COMPARE_LINK" >> "$CHANGELOG"
    fi
  fi
fi

# ─── 7. Resumen ──────────────────────────────────────────────────────────────
echo ""
echo "✅ changelog.md actualizado"
echo "   Sprint  : $SPRINT_NAME"
echo "   Versión : $CURRENT_VERSION → $NEW_VERSION ($BUMP_REASON)"
echo "   Fecha   : $DATE"
echo ""
echo "ℹ️  El archivo está modificado pero NO commitado."
echo "   Se incluirá en el commit de 'close-sprint.sh' automáticamente."
echo "   Para ver los cambios: git diff changelog.md"
