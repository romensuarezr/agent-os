#!/usr/bin/env bash
# close-sprint.sh — Archiva un sprint completado en docs/sprints/_archived/
# Uso: bash scripts/agent/close-sprint.sh sprint-07
#
# Solo archiva si TODAS las tareas del sprint están marcadas como ✅ o 🟢 Completada.
# Archiva también el archivo -research.md si existe.
# Si changelog.md fue modificado por update-changelog.sh, lo incluye en el mismo commit.
#
# PREREQUISITO: El sprint-XX.md ya tiene estado "✅ Completado" en la sección ## Estado.
# PREREQUISITO OPCIONAL: Haber ejecutado update-changelog.sh antes para que changelog.md
#   esté modificado y listo para incluirse en este commit.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "close-sprint.sh" \
      "bash scripts/agent/close-sprint.sh <nombre-sprint|--auto>" \
      "Archiva un sprint completado en docs/sprints/_archived/ y sus tareas asociadas, verificando guardias de finalización." \
      "<nombre-sprint>          Nombre o archivo del sprint a archivar (ej: sprint-11 o docs/sprints/sprint-11-core.md)" \
      "--auto                   Busca y archiva automáticamente los sprints marcados como completados" \
      "--release                Tras archivar, publica la GitHub Release de la versión del changelog (requiere gh autenticado; fail-soft)" \
      "--force-reason <TEXTO>   Justificación obligatoria y no vacía para FORCE=1 (o variable FORCE_REASON); queda asentada en el commit y en el sprint archivado (T-287)" \
      "FORCE=1                  Archiva el sprint aunque falten tareas; sin justificación explícita, fallo (T-287)" \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/close-sprint.sh sprint-11" \
      "ejemplo: bash scripts/agent/close-sprint.sh --auto"
  fi
done

# Pre-flight: verificación determinista de dependencias
for cmd in git grep mkdir basename wc; do
  if ! command -v "$cmd" &>/dev/null; then
    echo "❌ ERROR: Dependencia requerida no encontrada: $cmd" >&2
    echo "Guía: Instala $cmd en tu sistema antes de continuar." >&2
    exit 1
  fi
done

CREATE_RELEASE=false
FORCE_REASON="${FORCE_REASON:-}"
FORCE_REASON_CLEAN=""
POSITIONAL_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --release) CREATE_RELEASE=true; shift ;;
    --force) FORCE=1; shift ;;
    --force-reason)
      if [ $# -lt 2 ]; then
        echo "❌ ERROR (T-287): --force-reason requiere un texto de justificación no vacío." >&2
        exit 64
      fi
      FORCE_REASON="$2"; shift 2 ;;
    --force-reason=*) FORCE_REASON="${1#--force-reason=}"; shift ;;
    *) POSITIONAL_ARGS+=("$1"); shift ;;
  esac
done

ROOT="$(git rev-parse --show-toplevel)"
SPRINTS_DIR="$ROOT/docs/sprints"
ARCHIVE_DIR="$ROOT/docs/sprints/_archived"
if [ -f "$ROOT/CHANGELOG.md" ] && [ ! -f "$ROOT/changelog.md" ]; then
  CHANGELOG="$ROOT/CHANGELOG.md"
else
  CHANGELOG="$ROOT/changelog.md"
fi


# --- Validar argumento ---
if [ -z "${POSITIONAL_ARGS[0]:-}" ]; then
  RED='\033[0;31m'
  NC='\033[0m'
  echo -e "${RED}❌ ERROR: Uso incorrecto: bash scripts/agent/close-sprint.sh <nombre-sprint> o --auto${NC}"
  echo -e "${RED}Guía: Proporciona el identificador del sprint (ej: sprint-02) o usa --auto para detectar sprints marcados como completados.${NC}"
  exit 1
fi

if [ "${POSITIONAL_ARGS[0]:-}" = "--auto" ]; then
  echo "🔍 Buscando sprints completados en $SPRINTS_DIR..."
  FOUND_ANY=0
  shopt -s nullglob
  for f in "$SPRINTS_DIR"/sprint-*.md; do
    [ -f "$f" ] || continue
    [[ "$f" == *"-report.md" ]] && continue
    [[ "$f" == *"-research.md" ]] && continue
    [[ "$f" == *"-demo.md" ]] && continue
    [[ "$f" == *"-trial.md" ]] && continue
    SPRINT_NAME_BASE=$(basename "$f" .md)
    if grep -q "✅ Completado" "$f"; then
      echo "🚀 Detectado sprint completado: $SPRINT_NAME_BASE. Archivando..."
      if [ -n "$FORCE_REASON" ]; then
        bash "$0" "$SPRINT_NAME_BASE" --force-reason "$FORCE_REASON"
      else
        bash "$0" "$SPRINT_NAME_BASE"
      fi
      FOUND_ANY=1
    fi
  done
  shopt -u nullglob

  if [ "$FOUND_ANY" -eq 0 ]; then
    echo "✅ No hay sprints completados pendientes de archivar"
  fi
  exit 0
fi

# Normalización del identificador y ruta del sprint (Precision 1 T-146)
SPRINT_ARG="${POSITIONAL_ARGS[0]}"
SPRINT_NAME_INPUT="$(basename "$SPRINT_ARG" .md)"

if [ -f "$SPRINT_ARG" ]; then
  SPRINT_FILE="$SPRINT_ARG"
elif [ -f "$SPRINTS_DIR/${SPRINT_NAME_INPUT}.md" ]; then
  SPRINT_FILE="$SPRINTS_DIR/${SPRINT_NAME_INPUT}.md"
elif [ -f "$SPRINTS_DIR/${SPRINT_NAME_INPUT}-core.md" ]; then
  SPRINT_FILE="$SPRINTS_DIR/${SPRINT_NAME_INPUT}-core.md"
else
  SPRINT_FILE="$SPRINTS_DIR/${SPRINT_NAME_INPUT}.md"
fi

if [ ! -f "$SPRINT_FILE" ]; then
  RED='\033[0;31m'
  NC='\033[0m'
  echo -e "${RED}❌ ERROR: No encontrado: $SPRINT_FILE${NC}"
  echo -e "${RED}Guía: Asegúrate de que el nombre del sprint es correcto y que el archivo .md correspondiente está en docs/sprints/.${NC}"
  exit 1
fi

SPRINT_FULL="$(basename "$SPRINT_FILE" .md)"
SPRINT_BASE="${SPRINT_FULL%-core}"

# --- Verificar que el sprint está completado antes de archivar ---
TOTAL=$( (grep -E "^\|[[:space:]]*(\*\*)?T-|^-[[:space:]]*\[[ x/]\]" "$SPRINT_FILE" 2>/dev/null || true) | wc -l | tr -d '[:space:]')
DONE=$( (grep -E "^\|[[:space:]]*(\*\*)?T-|^-[[:space:]]*\[[ x/]\]" "$SPRINT_FILE" 2>/dev/null || true) | (grep -E "✅|🟢 Completada|\[x\]" 2>/dev/null || true) | wc -l | tr -d '[:space:]')

if [ "$TOTAL" -eq 0 ]; then
  YELLOW='\033[0;33m'
  NC='\033[0m'
  echo -e "${YELLOW}⚠️  WARNING: No se encontraron tareas (filas | T-XXX | o items - [ ] T-XXX) en $SPRINT_FULL.${NC}"
  echo -e "${YELLOW}Guía: Verifica que las tareas estén formateadas en tablas o listas en el archivo del sprint.${NC}"
  exit 1
fi

if [ "$DONE" -lt "$TOTAL" ]; then
  YELLOW='\033[0;33m'
  NC='\033[0m'
  echo -e "${YELLOW}⚠️  WARNING: Sprint incompleto: $DONE/$TOTAL tareas completadas.${NC}"
  echo -e "${YELLOW}Guía: Asegúrate de completar todas las tareas pendientes del sprint. Si deseas archivar de todas formas: FORCE=1 bash scripts/agent/close-sprint.sh $SPRINT_FULL --force-reason \"<justificación>\"${NC}"
  if [ "${FORCE:-0}" != "1" ]; then
    exit 1
  fi
  # T-287: FORCE=1 sin justificación explícita no archiva (fail-closed, antes
  # de tocar changelog ni sprint). La justificación se asienta en el commit
  # de cierre y en el propio sprint archivado.
  FORCE_REASON_CLEAN="$(printf '%s' "$FORCE_REASON" | tr '\n\r\t' '   ')"
  if [ -z "$(printf '%s' "$FORCE_REASON_CLEAN" | tr -d ' ')" ]; then
    RED='\033[0;31m'; NC='\033[0m'
    echo -e "${RED}❌ ERROR (T-287): FORCE=1 exige una justificación explícita no vacía (--force-reason \"<texto>\" o FORCE_REASON).${NC}" >&2
    echo -e "${RED}Guía: Sin justificación no hay archivado forzado; completa las tareas o justifica el cierre parcial.${NC}" >&2
    exit 1
  fi
  echo -e "${YELLOW}   ⚠️  FORCE=1 activo — archivando de todas formas. Justificación: $FORCE_REASON_CLEAN${NC}"
fi

# --- Detección y orquestación determinista de CHANGELOG (T-146) ---
# shellcheck source=scripts/agent/lib/release-version.sh
source "$SCRIPT_DIR/lib/release-version.sh" 2>/dev/null || {
    echo "ERROR: no se encuentra lib/release-version.sh; no puede leerse la versión del changelog." >&2
    exit 1
}
CHANGELOG_MODIFIED=false
VERSION_TAG=""

# 1. Comprobar si changelog.md ya está preparado (modificado en git o con cabecera del sprint)
CHANGELOG_PREPARED=false
if [ -f "$CHANGELOG" ]; then
  if [ -n "$(git -C "$ROOT" status --porcelain "$CHANGELOG" 2>/dev/null)" ]; then
    CHANGELOG_PREPARED=true
  elif grep -q -E "^## \[[0-9]+\.[0-9]+\.[0-9]+\] — (${SPRINT_BASE}|${SPRINT_FULL})([[:space:]]|—|$)" "$CHANGELOG" 2>/dev/null; then
    CHANGELOG_PREPARED=true
  fi
fi

if [ "$CHANGELOG_PREPARED" = true ]; then
  echo "ℹ️  changelog.md ya preparado o con cabecera para $SPRINT_BASE — respetando contenido sin re-generar."
else
  echo "⚙️  Auto-generando entrada determinista en changelog.md para $SPRINT_BASE..."
  # Precision 1: update-changelog.sh se invoca pasando estrictamente SPRINT_BASE
  if ! bash "$SCRIPT_DIR/update-changelog.sh" "$SPRINT_BASE"; then
    RED='\033[0;31m'; NC='\033[0m'
    echo -e "${RED}❌ ERROR: Falló la generación automática del changelog con update-changelog.sh.${NC}" >&2
    # Restaurar changelog si quedó parcialmente modificado (fail-closed)
    [ -f "$CHANGELOG" ] && git -C "$ROOT" checkout -- "$CHANGELOG" 2>/dev/null || true
    exit 1
  fi
fi

if [ -f "$CHANGELOG" ]; then
  if [ -n "$(git -C "$ROOT" status --porcelain "$CHANGELOG" 2>/dev/null)" ] || \
     ! git -C "$ROOT" diff --quiet "$CHANGELOG" 2>/dev/null || \
     ! git -C "$ROOT" diff --cached --quiet "$CHANGELOG" 2>/dev/null; then
    CHANGELOG_MODIFIED=true
    VERSION_TAG=$(agent_read_changelog_version "$CHANGELOG" || true)
    echo "📝 changelog.md modificado detectado — se incluirá en el commit."
    [ -n "$VERSION_TAG" ] && echo "   Versión detectada: v${VERSION_TAG}"
  elif grep -q -E "^## \[[0-9]+\.[0-9]+\.[0-9]+\] — (${SPRINT_BASE}|${SPRINT_FULL})([[:space:]]|—|$)" "$CHANGELOG" 2>/dev/null; then
    VERSION_TAG=$(agent_read_changelog_version "$CHANGELOG" || true)
    [ -n "$VERSION_TAG" ] && echo "   Versión detectada en changelog: v${VERSION_TAG}"
  fi
fi

# Fail-closed: si no estaba preparado y no se generó ninguna modificación en changelog, abortar
if [ "$CHANGELOG_MODIFIED" = false ] && [ "$CHANGELOG_PREPARED" = false ]; then
  RED='\033[0;31m'; NC='\033[0m'
  echo -e "${RED}❌ ERROR: update-changelog.sh no generó cambios en changelog.md para $SPRINT_BASE.${NC}" >&2
  [ -f "$CHANGELOG" ] && git -C "$ROOT" checkout -- "$CHANGELOG" 2>/dev/null || true
  exit 1
fi

# --- Staging ACOTADO: solo los ficheros propios de este script ---
# NO se usa un stage ciego de todo el árbol: eso se traga cambios ajenos. Aquí se
# stagean únicamente sprint + research + changelog (si cambió) + roadmap (si cambió).
OWN_FILES=""
add_own() {
  local f="$1"
  [ -f "$f" ] || return 0
  git -C "$ROOT" add "$f" && OWN_FILES="$OWN_FILES $f"
}

# Detectar modificaciones ajenas ANTES de stagear, para avisar sin mezclar
FOREIGN_BEFORE=$(git -C "$ROOT" status --porcelain 2>/dev/null | grep -vE "^..[[:space:]]+(docs/sprints/|CHANGELOG\.md|changelog\.md|roadmap\.md|ROADMAP\.md|\.agents/context/last-sync\.md|VERSION)" || true)
if [ -n "$FOREIGN_BEFORE" ]; then
  YELLOW='\033[0;33m'; NC='\033[0m'
  echo -e "${YELLOW}⚠️  Hay cambios AJENOS al cierre de sprint en el working tree:${NC}"
  printf '%s\n' "$FOREIGN_BEFORE" | head -10 | sed 's/^/     /'
  echo -e "${YELLOW}   NO se incluyen en el commit de archivado (staging acotado a los ficheros${NC}"
  echo -e "${YELLOW}   propios del script). Revísalos y commitéalos por separado.${NC}"
fi

# --- Archivar ---
# T-287: la justificación de FORCE=1 queda asentada también en el sprint file.
if [ "$DONE" -lt "$TOTAL" ] && [ "${FORCE:-0}" = "1" ]; then
  printf '\n> ⚠️ Archivado con FORCE=1 (T-287): %s (tareas completadas: %s/%s).\n' "$FORCE_REASON_CLEAN" "$DONE" "$TOTAL" >> "$SPRINT_FILE"
fi
mkdir -p "$ARCHIVE_DIR"
git -C "$ROOT" mv "$SPRINT_FILE" "$ARCHIVE_DIR/"
add_own "$ARCHIVE_DIR/${SPRINT_FULL}.md"
echo "📦 Archivado: ${SPRINT_FULL}.md → docs/sprints/_archived/"

# Archivar también el research file si existe (Precision 1: research = base-research.md)
RESEARCH_FILE="$SPRINTS_DIR/${SPRINT_BASE}-research.md"
[ -f "$RESEARCH_FILE" ] || RESEARCH_FILE="$SPRINTS_DIR/${SPRINT_FULL}-research.md"

if [ -f "$RESEARCH_FILE" ]; then
  git -C "$ROOT" mv "$RESEARCH_FILE" "$ARCHIVE_DIR/"
  add_own "$ARCHIVE_DIR/$(basename "$RESEARCH_FILE")"
  echo "📦 Archivado: $(basename "$RESEARCH_FILE") → docs/sprints/_archived/"
fi

# --- Incluir roadmap.md si fue modificado en este cierre ---
ROADMAP="$ROOT/roadmap.md"
[ -f "$ROADMAP" ] || ROADMAP="$ROOT/ROADMAP.md"
if [ -f "$ROADMAP" ]; then
  if ! git -C "$ROOT" diff --quiet "$ROADMAP" 2>/dev/null || \
     ! git -C "$ROOT" diff --cached --quiet "$ROADMAP" 2>/dev/null; then
    add_own "$ROADMAP"
    echo "🗺️  roadmap.md añadido al stage."
  fi
fi

# --- Incluir changelog.md si fue modificado ---
if [ "$CHANGELOG_MODIFIED" = true ]; then
  add_own "$CHANGELOG"
  echo "📋 changelog.md añadido al stage."
fi

# --- Sincronizar VERSION con la release (T-113) ---
if [ "$CHANGELOG_MODIFIED" = true ]; then
  if agent_sync_version "$ROOT" "$CHANGELOG"; then
    add_own "$ROOT/VERSION"
  else
    echo "   ⚠️  VERSION no se ha modificado." >&2
  fi
else
  echo "ℹ️  changelog.md sin cambios: VERSION no se toca."
fi

# --- Sincronizar last-sync.md con el cierre de sprint (T-181) ---
LAST_SYNC="$ROOT/.agents/context/last-sync.md"
if [ -f "$LAST_SYNC" ]; then
  SYNC_VER="${VERSION_TAG:-}"
  if [ -z "$SYNC_VER" ] && [ -f "$ROOT/VERSION" ]; then
    SYNC_VER="$(tr -d ' \r\n' < "$ROOT/VERSION" | sed 's/^v//')"
  fi
  [ -z "$SYNC_VER" ] && [ -f "$CHANGELOG" ] && SYNC_VER="$(agent_read_changelog_version "$CHANGELOG" || true)"

  if [ -n "$SYNC_VER" ]; then
    sed -i -E "s/^- \*\*Versión del core\*\*:.*$/- **Versión del core**: \`v${SYNC_VER}\` (\`changelog.md\` es la fuente de verdad; \`VERSION\` debe coincidir)/" "$LAST_SYNC"
  fi
  sed -i -E "s/^- \*\*Último sprint cerrado\*\*:.*$/- **Último sprint cerrado**: ${SPRINT_FULL} (archivado en \`docs\/sprints\/_archived\/\`)/" "$LAST_SYNC"
  sed -i -E "s/^- \*\*Sprint activo\*\*:.*$/- **Sprint activo**: ninguno (planificar con \/sprint-planning)/" "$LAST_SYNC"

  add_own "$LAST_SYNC"
  echo "📑 .agents/context/last-sync.md sincronizado y añadido al stage."
fi

# --- Regenerar y sincronizar skills-manifest.yaml automáticamente (T-249) ---
MANIFEST_GEN="$SCRIPT_DIR/generate-skills-manifest.sh"
MANIFEST_FILE="$ROOT/.agents/config/skills-manifest.yaml"
if [ -x "$MANIFEST_GEN" ] && [ -f "$MANIFEST_FILE" ]; then
  bash "$MANIFEST_GEN" --apply >/dev/null 2>&1 || true
  if ! git -C "$ROOT" diff --quiet "$MANIFEST_FILE" 2>/dev/null || \
     ! git -C "$ROOT" diff --cached --quiet "$MANIFEST_FILE" 2>/dev/null; then
    add_own "$MANIFEST_FILE"
    echo "🧩 skills-manifest.yaml regenerado y añadido al stage."
  fi
fi

# --- Verificación determinista de higiene en staging (T-163) ---
LOCATOR_HYGIENE="$SCRIPT_DIR/lib/locator-hygiene.sh"
if [ -f "$LOCATOR_HYGIENE" ]; then
  echo "🔍 Verificando higiene de frontera portable en el staging del sprint..."
  if ! bash "$LOCATOR_HYGIENE" --staged --path "$ROOT"; then
    RED='\033[0;31m'; NC='\033[0m'
    echo -e "${RED}❌ ERROR: Violación de frontera portable o literales privados detectados en el staging del sprint.${NC}" >&2
    echo -e "${RED}   Semántica fail-closed: subsana las rutas personales o secretos antes de archivar el sprint.${NC}" >&2
    exit 1
  fi
  echo "  ✅ Staging 100% limpio de literales privados."
fi

# --- Commit atómico ---
if [ -n "$VERSION_TAG" ]; then
  COMMIT_MSG="chore: archive ${SPRINT_FULL} [v${VERSION_TAG}]"
else
  COMMIT_MSG="chore: archive ${SPRINT_FULL}"
fi
# T-287: FORCE=1 deja su justificación en el mensaje del commit de cierre.
if [ "$DONE" -lt "$TOTAL" ] && [ "${FORCE:-0}" = "1" ]; then
  COMMIT_MSG="${COMMIT_MSG}"$'\n\n'"FORCE=1 (T-287): ${FORCE_REASON_CLEAN} (tareas completadas: ${DONE}/${TOTAL})"
fi

# Verificación post-condición del commit, compartida con close-task.sh (regla 8: no duplicar).
# shellcheck source=scripts/agent/lib/verify-commit.sh
source "$SCRIPT_DIR/lib/verify-commit.sh" 2>/dev/null || {
    echo "ERROR: no se encuentra lib/verify-commit.sh; el archivado no puede verificarse." >&2
    exit 1
}

if ! agent_verify_commit "$ROOT" "$COMMIT_MSG" "_archived/" "archivado del sprint a _archived/"; then
  exit 1
fi

# Re-chequeo post-cierre de higiene (T-163)
if [ -f "$LOCATOR_HYGIENE" ]; then
  bash "$LOCATOR_HYGIENE" --path "$ROOT" --tracked-only --quiet 2>/dev/null || true
fi

echo ""
echo "✅ $SPRINT_FULL archivado y commiteado ($DONE/$TOTAL tareas ✅)."
echo "   Commit: $COMMIT_MSG"
if [ "$CHANGELOG_MODIFIED" = true ]; then
  echo "   changelog.md incluido en el commit."
fi

# --- Reporte automático de orquestación y telemetría multi-agente (T-219) ---
ORCHESTRATION_REPORT="$SCRIPT_DIR/orchestration-report.sh"
if [ -f "$ORCHESTRATION_REPORT" ]; then
  echo ""
  bash "$ORCHESTRATION_REPORT" --sprint "$SPRINT_BASE" 2>/dev/null || true
fi

# --- Asesor determinista de memoria arquitectónica (ADR Advisor) (T-254) ---
ADR_ADVISOR="$SCRIPT_DIR/adr-advisor.sh"
if [ -f "$ADR_ADVISOR" ]; then
  echo ""
  bash "$ADR_ADVISOR" --sprint "$SPRINT_BASE" --check 2>/dev/null || true
fi

# --- Auditoría de ramas para git-gardener (100% solo lectura) ---
GIT_BRANCH_AUDIT="$SCRIPT_DIR/git-branch-audit.sh"
if [ -f "$GIT_BRANCH_AUDIT" ] && [ -x "$GIT_BRANCH_AUDIT" ]; then
  echo ""
  echo "📋 Generando auditoría de ramas para git-gardener..."
  bash "$GIT_BRANCH_AUDIT" --stale-days 15 --json 2>/dev/null || true
fi

# --- Escaneo de seguridad compacto (fail-soft, no rompe el cierre de docs) ---
SECURITY_SCAN="$SCRIPT_DIR/security-scan.sh"
if [ -f "$SECURITY_SCAN" ]; then
  echo ""
  echo "🔍 Ejecutando escaneo de seguridad (security-scan.sh --diff HEAD --json)..."
  bash "$SECURITY_SCAN" --diff HEAD --json 2>/dev/null || true
fi

# --- GitHub Release del sprint (--release, tras Decision Gate del operador) ---
if [ "$CREATE_RELEASE" = true ]; then
  echo ""
  REL_VER=""
  if [ -f "$ROOT/VERSION" ]; then
    REL_VER="$(tr -d '[:space:]' < "$ROOT/VERSION" 2>/dev/null || true)"
  fi
  if [ -z "$REL_VER" ] && [ -f "$CHANGELOG" ]; then
    REL_VER="$(grep -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "$CHANGELOG" 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' || true)"
  fi
  if [ -z "$REL_VER" ]; then
    echo "⚠️  Sin versión semver en VERSION ni changelog.md; release omitida."
  elif ! command -v gh >/dev/null 2>&1 || ! gh auth status >/dev/null 2>&1; then
    echo "⚠️  gh no disponible o sin autenticar; release v$REL_VER omitida (fail-soft). Créala tras el push con: gh release create v$REL_VER --notes-from-tag"
  elif gh release view "v$REL_VER" >/dev/null 2>&1; then
    echo "ℹ️  La release v$REL_VER ya existe en GitHub."
  else
    NOTES_TMP="$(mktemp)"
    awk -v ver="$REL_VER" '
      $0 ~ "^## \\[" ver "\\]" { capture=1; next }
      capture && /^## \[/ { capture=0 }
      capture { print }
    ' "$CHANGELOG" > "$NOTES_TMP" 2>/dev/null || true
    # T-293: release solo sobre el SHA pusheado en origin/main.
    # shellcheck source=scripts/agent/lib/release-notes.sh
    source "$SCRIPT_DIR/lib/release-notes.sh"
    TARGET_SHA=$(release_target_sha "$ROOT") || TARGET_SHA=""
    if [ -z "$TARGET_SHA" ]; then
      echo "⬆️  Pusheando main antes de la release..."
      git -C "$ROOT" push origin HEAD:main || true
      TARGET_SHA=$(release_target_sha "$ROOT") || TARGET_SHA=""
    fi
    if [ -z "$TARGET_SHA" ]; then
      echo "⚠️  Release v$REL_VER bloqueada: HEAD no está en origin/main."
    elif [ -s "$NOTES_TMP" ]; then
      gh release create "v$REL_VER" --target "$TARGET_SHA" --title "v$REL_VER" --notes-file "$NOTES_TMP" || echo "⚠️  No se pudo crear la release v$REL_VER."
    else
      gh release create "v$REL_VER" --target "$TARGET_SHA" --title "v$REL_VER" --generate-notes || echo "⚠️  No se pudo crear la release v$REL_VER."
    fi
    rm -f "$NOTES_TMP"
  fi
fi

# --- Issue fuente: comentar acta y cerrar (flujo de issues) ---
SPRINT_ARCHIVED=$(ls "$ROOT"/docs/sprints/_archived/sprint-*.md 2>/dev/null | tail -1)
ISSUE_NUM=$(grep -oiE 'fuente:.*issue #[0-9]+' "$SPRINT_ARCHIVED" 2>/dev/null | grep -oE '[0-9]+' | head -1 || true)
if [ -n "${ISSUE_NUM:-}" ] && command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
  ACTA=$(bash "$SCRIPT_DIR/sprint-step.sh" sprint-report "$(basename "$SPRINT_ARCHIVED" .md)" 2>/dev/null || true)
  gh issue comment "$ISSUE_NUM" --body "Sprint cerrado. Acta determinista:

$ACTA" && gh issue close "$ISSUE_NUM" --reason completed     && echo "✅ Issue fuente #$ISSUE_NUM cerrado con el acta."     || echo "⚠️  No se pudo cerrar el issue fuente #$ISSUE_NUM (fail-soft)."
fi
