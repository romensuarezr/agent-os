#!/usr/bin/env bash
set -euo pipefail

# sync.sh - Sincroniza las reglas globales y assets de Agent OS con un proyecto
# Uso: ./sync.sh [opciones] /ruta/al/proyecto
# Opciones:
#   --dry-run   Simula la sincronización y lista diferencias sin escribir en disco.
#   --force     Sobrescribe personalizaciones locales sin confirmación interactiva.
#   --skip-customized  (modo no interactivo seguro) Omite archivos personalizados localmente
#                     sin sobrescribirlos, solo los avisa.
#   --cleanup   Elimina archivos deprecados según assets-manifest.txt.
#   --remote    Sincroniza remotamente descargando efímeramente el core desde GitHub.
#   --commit    Sync en worktree temporal desde origin/main: rama sync/core-<sha>, push y PR en borrador. Nunca escribe en el checkout del operador.

TARGET_PROJECT=""
CLEANUP=false
FORCE=false
DRY_RUN=false
COMMIT=false
REMOTE=false
SKIP_CUSTOMIZED=false
REMOTE_REF="${AGENT_OS_REF:-main}"
CORE_REPO_URL="${AGENT_OS_CORE_URL:-https://github.com/romensuarezr/agent-os.git}"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --cleanup)
            CLEANUP=true
            shift
            ;;
        --force)
            FORCE=true
            shift
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --commit)
            COMMIT=true
            shift
            ;;
        --remote)
            REMOTE=true
            shift
            ;;
        --skip-customized)
            SKIP_CUSTOMIZED=true
            shift
            ;;
        --branch=*|--ref=*|--tag=*)
            REMOTE_REF="${1#*=}"
            REMOTE=true
            shift
            ;;
        --branch|--ref|--tag)
            REMOTE_REF="$2"
            REMOTE=true
            shift 2
            ;;
        -h|--help)
            echo "Uso: sync.sh [opciones] /ruta/al/proyecto"
            echo "Opciones:"
            echo "  --remote        Sincroniza remotamente descargando efímeramente el core desde GitHub."
            echo "  --branch=B      Rama remota a sincronizar con --remote (por defecto: main)."
            echo "  --tag=T         Tag remoto a sincronizar con --remote."
            echo "  --dry-run       Simula la sincronización y detecta diferencias sin escribir en disco."
            echo "  --force         Sobrescribe personalizaciones locales sin pedir confirmación."
            echo "  --skip-customized  (modo no interactivo seguro) Omite archivos personalizados locales sin sobrescribirlos."
            echo "  --cleanup       Elimina archivos deprecados marcados en assets-manifest.txt."
            echo "  --commit        Crea un commit local atómico en el satélite con los archivos modificados."
            echo "  -h, --help      Muestra esta ayuda."
            exit 0
            ;;
        *)
            if [ -z "$TARGET_PROJECT" ]; then
                TARGET_PROJECT="$1"
            fi
            shift
            ;;
    esac
done

# T-292: flags incompatibles abortan de inmediato, sin tocar disco.
if [ "$DRY_RUN" = true ] && [ "$COMMIT" = true ]; then
    echo "❌ ERROR: --dry-run y --commit son incompatibles." >&2
    exit 64
fi
if [ "$FORCE" = true ] && [ "$SKIP_CUSTOMIZED" = true ]; then
    echo "❌ ERROR: --force y --skip-customized son incompatibles." >&2
    exit 64
fi

# ==============================================================================
# PRE-FLIGHTS DETERMINISTAS (BLOQUE UNIFICADO)
# ==============================================================================
PREFLIGHT_FAIL=false

for cmd in git cp mkdir; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "❌ Error: Dependencia requerida '$cmd' no encontrada." >&2
        echo "💡 Guía: Instálala mediante: apt-get install -y $cmd (Linux) o brew install $cmd (macOS)." >&2
        PREFLIGHT_FAIL=true
    fi
done

if command -v gh >/dev/null 2>&1; then
    if ! gh auth status >/dev/null 2>&1; then
        echo "⚠️  Advertencia: 'gh' está instalado pero no autenticado." >&2
    fi
else
    echo "ℹ️  Nota: 'gh' no está instalado en PATH." >&2
fi

if command -v infisical >/dev/null 2>&1; then
    if ! infisical export --env=dev --dry-run >/dev/null 2>&1 && ! infisical user get >/dev/null 2>&1; then
        echo "⚠️  Advertencia: Infisical CLI instalado pero sin sesión activa detectada." >&2
    fi
else
    echo "ℹ️  Nota: 'infisical' CLI no encontrado en PATH." >&2
fi

if [ "$PREFLIGHT_FAIL" = true ]; then
    echo "❌ Fallo en pre-flights bloqueantes. Abortando." >&2
    exit 1
fi

if [ -z "$TARGET_PROJECT" ]; then
    if [ -d ".agents" ]; then
        TARGET_PROJECT="."
    else
        echo "❌ ERROR: Debes proporcionar la ruta al proyecto destino." >&2
        echo "💡 Guía: bash scripts/agent/sync.sh [opciones] /ruta/al/proyecto" >&2
        exit 1
    fi
fi

if [ ! -d "$TARGET_PROJECT" ]; then
    echo "❌ ERROR: El directorio destino no existe: $TARGET_PROJECT" >&2
    echo "💡 Guía: Verifica la ruta provista y asegúrate de que el proyecto existe antes de sincronizar." >&2
    exit 1
fi

if [ ! -w "$TARGET_PROJECT" ]; then
    echo "❌ ERROR: Sin permisos de escritura en el directorio destino: $TARGET_PROJECT" >&2
    echo "💡 Guía: Verifica los permisos de usuario sobre el directorio antes de sincronizar." >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/portable-timeout.sh"
DEFAULT_CORE="$(cd "$SCRIPT_DIR/../.." && pwd)"
AGENT_OS_PATH="${AGENT_OS_PATH:-$DEFAULT_CORE}"

REAL_AGENT_OS=$(realpath "$AGENT_OS_PATH" 2>/dev/null || echo "$AGENT_OS_PATH")
REAL_TARGET=$(realpath "$TARGET_PROJECT" 2>/dev/null || echo "$TARGET_PROJECT")

TEMP_CORE_DIR=""

# --commit nunca escribe en el checkout del operador: worktree temporal
# desde origin/main, rama sync/core-<sha>, push y PR en borrador.
if [ "$COMMIT" = true ] && [ "${SYNC_WORKTREE_MODE:-}" != "1" ] && [ "$REMOTE" = false ] \
   && git -C "$REAL_TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
   && git -C "$REAL_TARGET" rev-parse --verify -q origin/main >/dev/null; then
    CORE_SHORT=$(git -C "$AGENT_OS_PATH" rev-parse --short HEAD 2>/dev/null || echo unknown)
    SYNC_BRANCH="sync/core-$CORE_SHORT"
    if git -C "$REAL_TARGET" show-ref --verify -q "refs/heads/$SYNC_BRANCH" \
       || git -C "$REAL_TARGET" show-ref --verify -q "refs/remotes/origin/$SYNC_BRANCH"; then
        echo "ℹ️  Ya existe la rama $SYNC_BRANCH: no se crea otro sync. Revisa su PR."
        exit 0
    fi
    SYNC_WT_PARENT=$(mktemp -d); SYNC_WT="$SYNC_WT_PARENT/wt"
    git -C "$REAL_TARGET" worktree add -q -b "$SYNC_BRANCH" "$SYNC_WT" origin/main
    # Overrides locales sin trackear viajan al worktree para respetarlos.
    [ -f "$REAL_TARGET/.agents/config/sync-overrides.yaml" ] && \
        cp "$REAL_TARGET/.agents/config/sync-overrides.yaml" "$SYNC_WT/.agents/config/sync-overrides.yaml" 2>/dev/null || true
    SYNC_FLAGS=(--commit)
    [ "$SKIP_CUSTOMIZED" = true ] && SYNC_FLAGS+=(--skip-customized)
    [ "$FORCE" = true ] && SYNC_FLAGS+=(--force)
    [ "$CLEANUP" = true ] && SYNC_FLAGS+=(--cleanup)
    set +e
    SYNC_WORKTREE_MODE=1 AGENT_OS_PATH="$AGENT_OS_PATH" bash "$SCRIPT_DIR/sync.sh" "${SYNC_FLAGS[@]}" "$SYNC_WT"
    SYNC_RC=$?
    set -e
    if [ "$(git -C "$SYNC_WT" rev-parse HEAD)" != "$(git -C "$REAL_TARGET" rev-parse origin/main)" ]; then
        git -C "$REAL_TARGET" push -q origin "$SYNC_BRANCH" 2>/dev/null \
            && echo "✅ Rama $SYNC_BRANCH pusheada." || echo "⚠️  Push falló: la rama $SYNC_BRANCH queda local."
        if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
            (cd "$REAL_TARGET" && gh pr create --draft --base main --head "$SYNC_BRANCH" \
                --title "chore(agent-os): sync core $CORE_SHORT" \
                --body "Sync determinista desde core $CORE_SHORT en worktree temporal.") \
                || echo "⚠️  PR no creado: abre el PR de $SYNC_BRANCH contra main."
        else
            echo "ℹ️  Sin gh autenticado: abre el PR de $SYNC_BRANCH contra main."
        fi
    else
        echo "ℹ️  Sin cambios: no se crea commit ni PR."
        git -C "$REAL_TARGET" branch -q -D "$SYNC_BRANCH" 2>/dev/null || true
    fi
    git -C "$REAL_TARGET" worktree remove --force "$SYNC_WT" 2>/dev/null || true
    rm -rf "$SYNC_WT_PARENT"
    exit $SYNC_RC
fi

# Salvaguarda: sync.sh nunca debe ejecutarse sobre el propio núcleo de Agent OS
TARGET_ORIGIN="$(git -C "$REAL_TARGET" config --get remote.origin.url 2>/dev/null || true)"
if [ -f "$REAL_TARGET/tests/validate-control-plane.sh" ] || [[ "$TARGET_ORIGIN" =~ /agent-os(\.git)?$ ]]; then
    echo "ℹ️  Detectado el núcleo (Core) de Agent OS en $TARGET_PROJECT. 'sync.sh' está diseñado exclusivamente para sincronizar hacia proyectos satélites (hijos), no sobre el propio core."
    exit 0
fi

# Si se solicitó --remote, o si AGENT_OS_PATH y TARGET_PROJECT apuntan al mismo directorio (satélite autónomo)
if [ "$REMOTE" = true ] || [ "$REAL_AGENT_OS" = "$REAL_TARGET" ]; then
    if [ "$REAL_AGENT_OS" = "$REAL_TARGET" ] && [ "$REMOTE" = false ]; then
        echo "ℹ️  Detectado satélite autónomo (sin clon local del core). Activando sincronización remota desde GitHub..."
        REMOTE=true
    fi

    echo "📥 Aprovisionando efímeramente el núcleo Agent OS ($REMOTE_REF) desde $CORE_REPO_URL..."
    TEMP_CORE_DIR=$(mktemp -d 2>/dev/null || mktemp -d -t 'agent-os-core')
    trap 'rm -rf "$TEMP_CORE_DIR"' EXIT INT TERM

    DOWNLOAD_OK=false
    if command -v git >/dev/null 2>&1; then
        if git clone --depth 1 --branch "$REMOTE_REF" "$CORE_REPO_URL" "$TEMP_CORE_DIR" >/dev/null 2>&1; then
            DOWNLOAD_OK=true
        fi
    fi

    if [ "$DOWNLOAD_OK" = false ] && command -v curl >/dev/null 2>&1 && command -v tar >/dev/null 2>&1; then
        TARBALL_URL="https://github.com/romensuarezr/agent-os/archive/refs/heads/${REMOTE_REF}.tar.gz"
        if curl -fsSL --max-time 20 "$TARBALL_URL" 2>/dev/null | tar -xz -C "$TEMP_CORE_DIR" --strip-components=1 2>/dev/null; then
            DOWNLOAD_OK=true
        else
            TARBALL_URL="https://github.com/romensuarezr/agent-os/archive/refs/tags/${REMOTE_REF}.tar.gz"
            if curl -fsSL --max-time 20 "$TARBALL_URL" 2>/dev/null | tar -xz -C "$TEMP_CORE_DIR" --strip-components=1 2>/dev/null; then
                DOWNLOAD_OK=true
            fi
        fi
    fi

    if [ "$DOWNLOAD_OK" = true ] && [ -f "$TEMP_CORE_DIR/AGENTS.md" ]; then
        AGENT_OS_PATH="$TEMP_CORE_DIR"
        REAL_AGENT_OS=$(realpath "$AGENT_OS_PATH" 2>/dev/null || echo "$AGENT_OS_PATH")
        echo "✅ Núcleo Agent OS ($REMOTE_REF) aprovisionado temporalmente para la sincronización."
    else
        echo "❌ ERROR: No se pudieron obtener los assets del núcleo de Agent OS para el ref '$REMOTE_REF' desde $CORE_REPO_URL." >&2
        echo "💡 Guía: Verifica tu conexión a internet o especifica un directorio local válido mediante AGENT_OS_PATH." >&2
        exit 1
    fi
fi

# Validar que no se intente sincronizar el core sobre sí mismo
if [ "$REAL_AGENT_OS" = "$REAL_TARGET" ]; then
    echo "❌ ERROR: AGENT_OS_PATH y TARGET_PROJECT apuntan al mismo directorio." >&2
    echo "Guía: sync.sh sincroniza el core hacia proyectos hijos, nunca sobre sí mismo." >&2
    exit 1
fi

# Validar que AGENT_OS_PATH apunta a un core real de Agent OS con marcadores canónicos
if [ ! -f "$AGENT_OS_PATH/AGENTS.md" ] || [ ! -d "$AGENT_OS_PATH/.agents" ] || [ ! -d "$AGENT_OS_PATH/scripts/agent" ]; then
    echo "❌ ERROR: AGENT_OS_PATH ($AGENT_OS_PATH) no contiene los marcadores canónicos de un núcleo válido de Agent OS." >&2
    echo "💡 Guía: Asegúrate de que AGENT_OS_PATH contenga AGENTS.md, .agents/ y scripts/agent/." >&2
    exit 1
fi

# ==============================================================================
# GUARDIA 1: SNAPSHOT DE STAGED PREEXISTENTE SI SE USA --COMMIT
# ==============================================================================
if [ "$COMMIT" = true ] && [ "$DRY_RUN" = false ]; then
    if git -C "$TARGET_PROJECT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        PREEXISTING_STAGED=$(git -C "$TARGET_PROJECT" diff --cached --name-only 2>/dev/null || true)
        if [ -n "$PREEXISTING_STAGED" ]; then
            echo "❌ ERROR [Guardia 1]: Se detectaron cambios preexistentes en stage en el repositorio destino:" >&2
            while IFS= read -r f; do
                [ -n "$f" ] && echo "    - $f" >&2
            done <<< "$PREEXISTING_STAGED"
            echo "💡 Guía: Haz commit o unstage ('git reset HEAD') de tus cambios antes de ejecutar sync.sh con --commit." >&2
            exit 1
        fi
    else
        echo "⚠️  Aviso: El proyecto destino no es un repositorio git. Flag --commit ignorado." >&2
        COMMIT=false
    fi
fi

TOUCHED_FILES=()
SKIPPED_CUSTOMIZED_FILES=()
PREV_SYNC_SHA=""
if [ -f "$TARGET_PROJECT/.agents/context/last-sync.md" ]; then
    PREV_SYNC_SHA=$(grep -E '^commit:' "$TARGET_PROJECT/.agents/context/last-sync.md" 2>/dev/null | awk '{print $2}' | head -n 1 || true)
fi
DRY_RUN_CREATE=()
DRY_RUN_MODIFY=()
CORE_SHA=$(git -C "$AGENT_OS_PATH" rev-parse HEAD 2>/dev/null || echo "unknown")

AGENT_OS_RULES="$AGENT_OS_PATH/.agents/rules/global"
AGENT_OS_SCRIPTS="$AGENT_OS_PATH/scripts/agent"
AGENT_OS_OPS="$AGENT_OS_PATH/scripts/ops"
AGENT_OS_SKILLS="$AGENT_OS_PATH/.agents/skills"
AGENT_OS_PROFILES="$AGENT_OS_PATH/.agents/profiles"
AGENT_OS_GOALS="$AGENT_OS_PATH/templates/goals"
TARGET_RULES="$TARGET_PROJECT/.agents/rules"
TARGET_SCRIPTS="$TARGET_PROJECT/scripts/agent"
TARGET_OPS="$TARGET_PROJECT/scripts/ops"
TARGET_SKILLS="$TARGET_PROJECT/.agents/skills"
TARGET_PROFILES="$TARGET_PROJECT/.agents/profiles"
TARGET_GOALS="$TARGET_PROJECT/templates/goals"

# §3 bidireccional: detectar skills propias del satélite (directorios en
# .agents/skills/ sin par en el core o paquetes locales con SKILL.md). Se usa
# para proteger .agents/config/skills-manifest.yaml tras el sync: nunca se
# sobrescribe destructivamente sin regenerar fusionando core + locales.
SATELLITE_HAS_OWN_SKILLS=false
if [ -d "$TARGET_SKILLS" ]; then
    for _entry in "$TARGET_SKILLS"/*; do
        [ -e "$_entry" ] || continue
        _name=$(basename "$_entry")
        if [ -d "$_entry" ] && [ ! -e "$AGENT_OS_SKILLS/$_name" ]; then
            SATELLITE_HAS_OWN_SKILLS=true
            break
        fi
        if [ -d "$_entry" ] && [ -f "$_entry/SKILL.md" ] && [ ! -f "$AGENT_OS_SKILLS/$_name/SKILL.md" ] && [ ! -f "$AGENT_OS_SKILLS/$_name" ]; then
            SATELLITE_HAS_OWN_SKILLS=true
            break
        fi
    done
fi

if [ "$DRY_RUN" = true ]; then
    echo "🔍 [DRY-RUN] Simulando sincronización con $TARGET_PROJECT (cero escrituras en disco)..."
else
    echo "🔄 Sincronizando Agent OS con $TARGET_PROJECT..."
fi

if [ "$CORE_SHA" = "unknown" ] && [ -n "$TEMP_CORE_DIR" ]; then
    CORE_SHA=$(portable_timeout 3 git ls-remote "$CORE_REPO_URL" "refs/heads/$REMOTE_REF" 2>/dev/null | awk '{print $1}' || echo "")
    [ -z "$CORE_SHA" ] && CORE_SHA="remote-${REMOTE_REF}"
fi

# Comprobar actualizaciones de Agent OS Core remoto (solo en modo local)
if [ "$REMOTE" = false ] && [ -d "$AGENT_OS_PATH/.git" ]; then
    AGENT_OS_LOCAL=$(git -C "$AGENT_OS_PATH" rev-parse HEAD 2>/dev/null || true)
    AGENT_OS_REMOTE=$(portable_timeout 3 git -C "$AGENT_OS_PATH" ls-remote origin HEAD 2>/dev/null | cut -f1 || true)
    if [[ -n "$AGENT_OS_REMOTE" && -n "$AGENT_OS_LOCAL" && "$AGENT_OS_LOCAL" != "$AGENT_OS_REMOTE" ]]; then
        echo "⚠️  WARNING: El núcleo tiene actualizaciones pendientes en origin/main." >&2
        echo "💡 Guía: Haz 'git pull' en $AGENT_OS_PATH antes de propagar cambios a los proyectos hijos." >&2
        echo "---" >&2
    fi
fi

if [ ! -d "$TARGET_RULES" ]; then
    echo "❌ ERROR: La carpeta $TARGET_RULES no existe." >&2
    echo "💡 Guía: Ejecuta 'bash scripts/agent/install.sh $TARGET_PROJECT' primero para configurar la estructura base." >&2
    exit 1
fi

# ==============================================================================
# FUNCIÓN HELPER: SINCRONIZACIÓN NO DESTRUCTIVA DE UN FICHERO
# ==============================================================================

# Manifiesto de personalización del satélite: .agents/config/sync-overrides.yaml
# Entradas:  - path: <ruta> / motivo / fecha / alcance: satelite|generico
is_declared_override() {
    local rel="$1" manifest="$TARGET_PROJECT/.agents/config/sync-overrides.yaml"
    [ -f "$manifest" ] || return 1
    local line declared
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            *path:*) ;;
            *) continue ;;
        esac
        declared="${line#*path:}"
        declared="${declared#"${declared%%[![:space:]]*}"}"
        declared="${declared%"${declared##*[![:space:]]}"}"
        declared="${declared%\"}"; declared="${declared#\"}"
        declared="${declared%\'}"; declared="${declared#\'}"
        [ "$declared" = "$rel" ] && return 0
    done < "$manifest"
    return 1
}

sync_file() {
    local src="$1"
    local dst="$2"
    local label="${3:-$(basename "$src")}"

    # Caso 1: El archivo no existe en destino -> Se crea
    if [ ! -f "$dst" ]; then
        if [ "$DRY_RUN" = true ]; then
            echo "    [dry-run] crear: $label"
            DRY_RUN_CREATE+=("${dst#"$TARGET_PROJECT/"}")
        else
            mkdir -p "$(dirname "$dst")"
            cp "$src" "$dst"
            echo "    [creado] $label"
            TOUCHED_FILES+=("${dst#"$TARGET_PROJECT/"}")
        fi
        return 0
    fi

    # Caso 2: El archivo existe y es idéntico -> Sin cambios
    if cmp -s "$src" "$dst"; then
        if [ "$DRY_RUN" = true ]; then
            echo "    [dry-run] idéntico: $label"
        else
            echo "    [sync] $label (idéntico)"
        fi
        return 0
    fi

    # Caso 3: El archivo existe y difiere del core (personalización o actualización)
    if [ "$DRY_RUN" = true ]; then
        echo "    [dry-run] diferir: $label (personalización local o actualización disponible)"
        DRY_RUN_MODIFY+=("${dst#"$TARGET_PROJECT/"}")
        return 0
    fi

    # --skip-customized (seguro, §3): omitir sin sobrescribir, con aviso explícito.
    # Tiene precedencia sobre --force solo si se pasa explícitamente; --force
    # sin --skip-customized conserva su semántica histórica (sobrescribir).
    if [ "$SKIP_CUSTOMIZED" = true ] && [ "$FORCE" != true ]; then
        local rel_path="${dst#"$TARGET_PROJECT/"}"
        local core_rel_path="${src#"$AGENT_OS_PATH/"}"
        # Si el archivo en el satélite es idéntico al del core en PREV_SYNC_SHA, actualízalo
        if [ -n "${PREV_SYNC_SHA:-}" ] && [ -n "$core_rel_path" ] && \
           git -C "$AGENT_OS_PATH" cat-file -e "${PREV_SYNC_SHA}:${core_rel_path}" 2>/dev/null; then
            if cmp -s "$dst" <(git -C "$AGENT_OS_PATH" show "${PREV_SYNC_SHA}:${core_rel_path}" 2>/dev/null); then
                cp "$src" "$dst"
                echo "    [actualizado] $label (sin cambios locales desde ${PREV_SYNC_SHA:0:7})"
                TOUCHED_FILES+=("$rel_path")
                return 0
            fi
        fi
        if is_declared_override "$rel_path"; then
            echo "    [override declarado] $label (respetado, no pendiente)"
            return 0
        fi
        SKIPPED_CUSTOMIZED_FILES+=("$rel_path")
        echo "    ⏭️ Omitido por personalización local sin declarar: $label"
        return 0
    fi

    if [ "$FORCE" = true ]; then
        if is_declared_override "${dst#"$TARGET_PROJECT/"}"; then
            echo "    [override declarado] $label (respetado incluso con --force)"
            return 0
        fi
        # T-292: backup preventivo de la personalización local.
        cp "$dst" "$dst.bak-sync-$(date -u +%Y%m%dT%H%M%SZ)"
        cp "$src" "$dst"
        echo "    [force] sobrescrito: $label (backup .bak-sync-*)"
        TOUCHED_FILES+=("${dst#"$TARGET_PROJECT/"}")
        return 0
    fi

    # Sin --force: comportamiento según TTY
    if [ -t 0 ]; then
        echo -n "⚠️  Personalización local en $label difiere del core. ¿Sobrescribir con versión del core? (s/N): "
        local resp=""
        read -r resp || resp="n"
        resp=$(echo "$resp" | tr '[:upper:]' '[:lower:]')
        if [[ "$resp" == "s" || "$resp" == "si" ]]; then
            cp "$dst" "$dst.bak-sync-$(date -u +%Y%m%dT%H%M%SZ)"
            cp "$src" "$dst"
            echo "    [sobrescrito] $label"
            TOUCHED_FILES+=("${dst#"$TARGET_PROJECT/"}")
        else
            SKIPPED_CUSTOMIZED_FILES+=("${dst#"$TARGET_PROJECT/"}")
            echo "    [omitido] $label mantenido sin cambios"
        fi
    else
        # Entorno no interactivo (CI, script, agentes): OMITIR sin bloquear stdin
        SKIPPED_CUSTOMIZED_FILES+=("${dst#"$TARGET_PROJECT/"}")
        echo "    ⚠️  Aviso: Omitido por personalización local (difiere del core): $label. Usa --force para sobrescribir."
    fi
}

# ==============================================================================
# NIVEL 1 & 2: RESUMEN DE CAMBIOS, SNIPPET Y COMMIT OPT-IN
# ==============================================================================

# 1. Reglas globales
echo "  Sincronizando reglas..."
if [ -d "$AGENT_OS_RULES" ]; then
    for rule in "$AGENT_OS_RULES"/*.md; do
        [ -f "$rule" ] || continue
        rname=$(basename "$rule")
        sync_file "$rule" "$TARGET_RULES/$rname" "regla: $rname"
    done
fi

# 2. Workflows
if [ -d "$TARGET_PROJECT/.agents/workflows" ]; then
    echo "  Sincronizando workflows..."
    AGENT_OS_WORKFLOWS="$AGENT_OS_PATH/.agents/workflows"
    TARGET_WORKFLOWS="$TARGET_PROJECT/.agents/workflows"
    if [ -d "$AGENT_OS_WORKFLOWS" ]; then
        for wf in "$AGENT_OS_WORKFLOWS"/*.md; do
            [ -f "$wf" ] || continue
            wname=$(basename "$wf")
            sync_file "$wf" "$TARGET_WORKFLOWS/$wname" "workflow: $wname"
        done
        # Proyectar adaptadores estáticos multi-harness (OpenCode commands)
        if [ -f "$AGENT_OS_PATH/scripts/agent/lib/project-harness.sh" ]; then
            source "$AGENT_OS_PATH/scripts/agent/lib/project-harness.sh"
            if [ "$DRY_RUN" = false ]; then
                project_opencode_commands "$TARGET_PROJECT"
            fi
        fi
    fi
fi

# 3. Scripts de agente
if [ -d "$TARGET_SCRIPTS" ]; then
    echo "  Sincronizando scripts..."
    if [ -d "$AGENT_OS_SCRIPTS" ]; then
        for script in "$AGENT_OS_SCRIPTS"/*.sh "$AGENT_OS_SCRIPTS"/*.py; do
            [ -f "$script" ] || continue
            scname=$(basename "$script")
            sync_file "$script" "$TARGET_SCRIPTS/$scname" "script: $scname"
            if [ "$DRY_RUN" = false ]; then
                chmod +x "$TARGET_SCRIPTS/$scname" 2>/dev/null || true
            fi
        done
        if [ -d "$AGENT_OS_SCRIPTS/lib" ]; then
            for lib_file in "$AGENT_OS_SCRIPTS/lib"/*.sh "$AGENT_OS_SCRIPTS/lib"/*.py; do
                [ -f "$lib_file" ] || continue
                lfname=$(basename "$lib_file")
                sync_file "$lib_file" "$TARGET_SCRIPTS/lib/$lfname" "lib: $lfname"
                if [ "$DRY_RUN" = false ]; then
                    chmod +x "$TARGET_SCRIPTS/lib/$lfname" 2>/dev/null || true
                fi
            done
        fi
        if [ "$DRY_RUN" = false ]; then
            chmod +x "$TARGET_SCRIPTS/verify-goal.sh" "$TARGET_SCRIPTS/worktree-dispatch.sh" "$TARGET_SCRIPTS/worktree-merge.sh" "$TARGET_SCRIPTS/promote-to-main.sh" 2>/dev/null || true
        fi
    fi
fi

# 3b. Scripts de operaciones (scripts/ops)
if [ -d "$AGENT_OS_OPS" ]; then
    echo "  Sincronizando scripts de operaciones (scripts/ops)..."
    for ops_sc in "$AGENT_OS_OPS"/*.sh "$AGENT_OS_OPS"/*.py; do
        [ -f "$ops_sc" ] || continue
        ops_name=$(basename "$ops_sc")
        sync_file "$ops_sc" "$TARGET_OPS/$ops_name" "ops: $ops_name"
        if [ "$DRY_RUN" = false ]; then
            chmod +x "$TARGET_OPS/$ops_name" 2>/dev/null || true
        fi
    done
fi

# 4. Skills (sincroniza solo skills activas en destino, sin reintroducir descartadas)
if [ -d "$AGENT_OS_SKILLS" ]; then
    echo "  Sincronizando skills activas en destino..."
    mkdir -p "$TARGET_SKILLS"
    # Skills obligatorias/base que SÍ se crean en el satélite aunque no existan allí
    MANDATORY_SKILLS="orchestrator inferencia-gratuita"
    for skill in "$AGENT_OS_SKILLS"/*; do
        [ -e "$skill" ] || continue
        skill_name=$(basename "$skill")
        
        # Determinar si es skill obligatoria (sí se crea aunque no exista en destino)
        is_mandatory=false
        for mandatory in $MANDATORY_SKILLS; do
            if [ "$skill_name" = "$mandatory" ]; then
                is_mandatory=true
                break
            fi
        done
        
        # Si el proyecto hijo no tiene instalada esta skill, verificar si tiene la versión legacy .md
        if [ ! -e "$TARGET_SKILLS/$skill_name" ]; then
            if [ -f "$TARGET_SKILLS/${skill_name}.md" ]; then
                if [ "$DRY_RUN" = true ]; then
                    echo "    [dry-run] migrar skill legacy: ${skill_name}.md -> ${skill_name}/SKILL.md"
                else
                    echo "    📦 Migrando skill legacy ${skill_name}.md -> ${skill_name}/..."
                    mkdir -p "$TARGET_SKILLS/$skill_name"
                    if git -C "$TARGET_PROJECT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
                        git -C "$TARGET_PROJECT" rm -f ".agents/skills/${skill_name}.md" >/dev/null 2>&1 || true
                    fi
                    mv "$TARGET_SKILLS/${skill_name}.md" "$TARGET_SKILLS/$skill_name/SKILL.md" 2>/dev/null || true
                    TOUCHED_FILES+=(".agents/skills/${skill_name}.md")
                fi
            elif [ "$is_mandatory" = true ]; then
                # Skill obligatoria: se crea en el satélite aunque no exista
                if [ "$DRY_RUN" = true ]; then
                    echo "    [dry-run] crear skill obligatoria: $skill_name"
                    DRY_RUN_CREATE+=(".agents/skills/$skill_name/")
                else
                    echo "    [crear] skill obligatoria: $skill_name"
                    mkdir -p "$TARGET_SKILLS/$skill_name"
                    # Sincronizar recursivamente desde el core
                    while IFS= read -r fsrc; do
                        rel_path="${fsrc#"$AGENT_OS_SKILLS/"}"
                        fdst="$TARGET_SKILLS/$rel_path"
                        sync_file "$fsrc" "$fdst" "skill: $rel_path"
                    done < <(find "$skill" -type f)
                    TOUCHED_FILES+=(".agents/skills/$skill_name/")
                fi
                continue
            else
                if [ "$DRY_RUN" = true ]; then
                    echo "    [dry-run] omitir skill no presente en hijo: $skill_name"
                fi
                continue
            fi
        fi

        if [ -d "$skill" ]; then
            # Sincronizar recursivamente respetando personalizaciones locales
            while IFS= read -r fsrc; do
                rel_path="${fsrc#"$AGENT_OS_SKILLS/"}"
                fdst="$TARGET_SKILLS/$rel_path"
                sync_file "$fsrc" "$fdst" "skill: $rel_path"
            done < <(find "$skill" -type f)
        elif [ -f "$skill" ]; then
            sync_file "$skill" "$TARGET_SKILLS/$skill_name" "skill: $skill_name"
        fi
    done
fi

# §3 Protección de skills-manifest.yaml: NO se ejecuta aquí.
# La sincronización de .agents/config (6b) aún no ha ocurrido; la protección
# se aplica DESPUÉS de 6b/6c (ver bloque al final de la sincronización de
# configs), cuando el manifiesto ya pudo ser sobrescrito, regenerándolo con
# el generador propio del satélite para fusionar skills core + locales.

# 5. Perfiles de agente
if [ -d "$AGENT_OS_PROFILES" ]; then
    echo "  Sincronizando perfiles..."
    mkdir -p "$TARGET_PROFILES"
    for profile in "$AGENT_OS_PROFILES"/*; do
        [ -f "$profile" ] || continue
        pname=$(basename "$profile")
        sync_file "$profile" "$TARGET_PROFILES/$pname" "perfil: $pname"
    done
fi

# 6. Templates de metas
if [ -d "$AGENT_OS_GOALS" ]; then
    echo "  Sincronizando templates de metas..."
    mkdir -p "$TARGET_GOALS"
    for goal_tmpl in "$AGENT_OS_GOALS"/*; do
        [ -f "$goal_tmpl" ] || continue
        gname=$(basename "$goal_tmpl")
        sync_file "$goal_tmpl" "$TARGET_GOALS/$gname" "meta: $gname"
    done
fi

# 6b. Configuraciones runtime base (excluyendo explícitamente fleet.yaml privado)
if [ -d "$AGENT_OS_PATH/.agents/config" ] && [ -d "$TARGET_PROJECT/.agents/config" ]; then
    echo "  Sincronizando configuraciones runtime base..."
    for cfg in "$AGENT_OS_PATH/.agents/config"/*; do
        [ -f "$cfg" ] || continue
        cfg_name=$(basename "$cfg")
        # EXCLUSIÓN CRÍTICA: Nunca sincronizar overlays privados de flota
        if [ "$cfg_name" = "fleet.yaml" ] || [ "$cfg_name" = "fleet.local.yaml" ]; then
            continue
        fi
        # NO sincronizar model-inventory.yaml (se genera localmente en cada proyecto)
        if [ "$cfg_name" = "model-inventory.yaml" ]; then
            continue
        fi
        # §3: skills-manifest.yaml del satélite no se sobrescribe en 6b; se
        # regenera fusionando core + locales tras esta sección (ver 6d).
        if [ "$cfg_name" = "skills-manifest.yaml" ] && [ "$SATELLITE_HAS_OWN_SKILLS" = true ]; then
            echo "    ⏭️ Omitido por protección §3 (skills-manifest.yaml con skills locales; se regenera tras sincronizar): config: $cfg_name"
            continue
        fi
        sync_file "$cfg" "$TARGET_PROJECT/.agents/config/$cfg_name" "config: $cfg_name"
    done
fi

# 6c. Sincronizar model-denylist.yaml (obligatorio, se crea aunque no exista en destino)
MODEL_DENYLIST_SRC="$AGENT_OS_PATH/.agents/config/model-denylist.yaml"
MODEL_DENYLIST_DST="$TARGET_PROJECT/.agents/config/model-denylist.yaml"
if [ -f "$MODEL_DENYLIST_SRC" ]; then
    echo "  Sincronizando model-denylist.yaml..."
    if [ "$DRY_RUN" = true ]; then
        if [ ! -f "$MODEL_DENYLIST_DST" ]; then
            echo "    [dry-run] crear: config: model-denylist.yaml"
            DRY_RUN_CREATE+=(".agents/config/model-denylist.yaml")
        elif ! cmp -s "$MODEL_DENYLIST_SRC" "$MODEL_DENYLIST_DST"; then
            echo "    [dry-run] diferir: config: model-denylist.yaml (personalización local o actualización disponible)"
            DRY_RUN_MODIFY+=(".agents/config/model-denylist.yaml")
        else
            echo "    [dry-run] idéntico: config: model-denylist.yaml"
        fi
    else
        mkdir -p "$(dirname "$MODEL_DENYLIST_DST")"
        if [ ! -f "$MODEL_DENYLIST_DST" ] || ! cmp -s "$MODEL_DENYLIST_SRC" "$MODEL_DENYLIST_DST"; then
            cp "$MODEL_DENYLIST_SRC" "$MODEL_DENYLIST_DST"
            echo "    [sincronizado] config: model-denylist.yaml"
            TOUCHED_FILES+=(".agents/config/model-denylist.yaml")
        else
            echo "    [sync] config: model-denylist.yaml (idéntico)"
        fi
    fi
fi

# 6d. §3 Protección de skills-manifest.yaml (tras 6b/6c, solo sin --dry-run):
# si el satélite tiene skills propias, regenerar el manifiesto con su propio
# generador para mantener tanto skills del core como locales, en vez de
# dejar la copia (potencialmente destructiva) del core de 6b.
if [ "$DRY_RUN" = false ] && [ "$SATELLITE_HAS_OWN_SKILLS" = true ]; then
    if [ -f "$TARGET_PROJECT/scripts/agent/generate-skills-manifest.sh" ]; then
        echo "  🔧 Protegiendo skills-manifest.yaml: ejecutando generate-skills-manifest.sh --apply en el satélite (fusiona core + locales)..."
        ( cd "$TARGET_PROJECT" && bash scripts/agent/generate-skills-manifest.sh --apply ) 2>&1 || echo "⚠️  advertencia: generate-skills-manifest.sh --apply falló; se conserva el manifest actual en el satélite."
        if [ -f "$TARGET_PROJECT/.agents/config/skills-manifest.yaml" ]; then
            TOUCHED_FILES+=(".agents/config/skills-manifest.yaml")
        fi
    else
        echo "  ⚠️  skills-manifest.yaml: el satélite tiene skills propias pero no existe scripts/agent/generate-skills-manifest.sh para fusionarlas; se conserva el manifiesto actual."
    fi
fi

# 7. Propagar templates de docs y templates de root a proyectos hijos existentes
echo "  Propagando templates de documentación faltantes..."
if [ -d "$AGENT_OS_PATH/templates/docs" ]; then
    mkdir -p "$TARGET_PROJECT/docs"
    for tmpl in "$AGENT_OS_PATH/templates/docs"/*; do
        [ -f "$tmpl" ] || continue
        fname=$(basename "$tmpl")
        existing_fuzzy=""
        if [ "$fname" = "mvp-tracker.md" ]; then
            existing_fuzzy=$( (find "$TARGET_PROJECT" -maxdepth 1 -type f \( -iname "*mvp*" -o -iname "*track*" \) 2>/dev/null || true; find "$TARGET_PROJECT/docs" -maxdepth 1 -type f \( -iname "*mvp*" -o -iname "*track*" \) 2>/dev/null || true) | head -n 1 || true )
        elif [ "$fname" = "implemented.md" ]; then
            existing_fuzzy=$( (find "$TARGET_PROJECT" -maxdepth 1 -type f \( -iname "*implement*" -o -iname "*hito*" -o -iname "*milestone*" \) 2>/dev/null || true; find "$TARGET_PROJECT/docs" -maxdepth 1 -type f \( -iname "*implement*" -o -iname "*hito*" -o -iname "*milestone*" \) 2>/dev/null || true) | head -n 1 || true )
        fi
        if [ -z "$existing_fuzzy" ] && [ ! -f "$TARGET_PROJECT/docs/$fname" ]; then
            if [ "$DRY_RUN" = true ]; then
                echo "    [dry-run] propagar template doc: $fname"
            else
                cp "$tmpl" "$TARGET_PROJECT/docs/$fname"
                echo "    [propagado] template doc: $fname"
                TOUCHED_FILES+=("docs/$fname")
            fi
        fi
    done
fi

if [ -d "$AGENT_OS_PATH/templates/root" ]; then
    for tmpl in "$AGENT_OS_PATH/templates/root"/*; do
        [ -f "$tmpl" ] || continue
        fname=$(basename "$tmpl")
        existing_fuzzy=""
        if [ "$fname" = "roadmap.md" ]; then
            existing_fuzzy=$(find "$TARGET_PROJECT" -maxdepth 1 -type f \( -iname "*road*" -o -iname "*map*" \) 2>/dev/null | head -n 1 || true)
        elif [ "$fname" = "changelog.md" ]; then
            existing_fuzzy=$(find "$TARGET_PROJECT" -maxdepth 1 -type f \( -iname "*change*" -o -iname "*log*" -o -iname "*history*" \) 2>/dev/null | head -n 1 || true)
        elif [ "$fname" = "VERSION" ]; then
            existing_fuzzy=$(find "$TARGET_PROJECT" -maxdepth 1 -type f -iname "VERSION" 2>/dev/null | head -n 1 || true)
        elif [ "$fname" = "AGENTS.md" ]; then
            existing_fuzzy=$(find "$TARGET_PROJECT" -maxdepth 1 -type f \( -iname "*agents*.md" -o -iname "*agent.md" \) 2>/dev/null | head -n 1 || true)
        fi
        if [ -z "$existing_fuzzy" ] && [ ! -f "$TARGET_PROJECT/$fname" ]; then
            if [ "$DRY_RUN" = true ]; then
                echo "    [dry-run] propagar template root: $fname"
            else
                if [ "$fname" = "AGENTS.md" ] || [ "$fname" = "roadmap.md" ]; then
                    target_pname=$(basename "$(cd "$TARGET_PROJECT" 2>/dev/null && pwd || echo "$TARGET_PROJECT")")
                    sed "s/{{PROJECT_NAME}}/$target_pname/g" "$tmpl" > "$TARGET_PROJECT/$fname"
                else
                    cp "$tmpl" "$TARGET_PROJECT/$fname"
                fi
                echo "    [propagado] template root: $fname"
                TOUCHED_FILES+=("$fname")
            fi
        fi
    done
fi

# Propagar plantilla de onboarding si falta
PROJECT_ONBOARDING_SRC="$AGENT_OS_PATH/.agents/templates/AGENT_ONBOARDING.project.md"
TARGET_ONBOARDING="$TARGET_PROJECT/.agents/AGENT_ONBOARDING.md"
if [ -f "$PROJECT_ONBOARDING_SRC" ] && [ ! -f "$TARGET_ONBOARDING" ]; then
    if [ "$DRY_RUN" = true ]; then
        echo "    [dry-run] propagar plantilla: .agents/AGENT_ONBOARDING.md"
    else
        cp "$PROJECT_ONBOARDING_SRC" "$TARGET_ONBOARDING"
        echo "    [propagado] plantilla: .agents/AGENT_ONBOARDING.md"
        TOUCHED_FILES+=(".agents/AGENT_ONBOARDING.md")
    fi
fi

# 8. Sincronizar marcas de contexto (solo si no es dry-run)
mkdir -p "$TARGET_PROJECT/.agents/context"
if [ "$DRY_RUN" = false ]; then
    if [ -f "$AGENT_OS_PATH/changelog.md" ]; then
        if [ ! -f "$TARGET_PROJECT/.agents/context/agent-os-changelog.md" ] || ! cmp -s "$AGENT_OS_PATH/changelog.md" "$TARGET_PROJECT/.agents/context/agent-os-changelog.md"; then
            cp "$AGENT_OS_PATH/changelog.md" "$TARGET_PROJECT/.agents/context/agent-os-changelog.md"
            echo "  Sincronizando changelog del core..."
            TOUCHED_FILES+=(".agents/context/agent-os-changelog.md")
        fi
    fi
    CORE_VER=""
    if [ -f "$AGENT_OS_PATH/VERSION" ]; then
        CORE_VER=$(tr -d '[:space:]' < "$AGENT_OS_PATH/VERSION" 2>/dev/null || true)
    fi
    [ -z "$CORE_VER" ] && CORE_VER="unknown"
    NEW_LAST_SYNC=$(mktemp)
    {
        date -u +%Y-%m-%d
        echo "version: $CORE_VER"
        echo "tag: v${CORE_VER#v}"
        echo "commit: $CORE_SHA"
    } > "$NEW_LAST_SYNC"
    # T-292: la marca no avanza si la sincronización no fue completa.
    if [ "${#SKIPPED_CUSTOMIZED_FILES[@]}" -gt 0 ]; then
        echo "  ⚠️  last-sync.md no avanza: ${#SKIPPED_CUSTOMIZED_FILES[@]} activo(s) pendiente(s) por personalización local."
    elif [ ! -f "$TARGET_PROJECT/.agents/context/last-sync.md" ] || ! cmp -s "$NEW_LAST_SYNC" "$TARGET_PROJECT/.agents/context/last-sync.md"; then
        cp "$NEW_LAST_SYNC" "$TARGET_PROJECT/.agents/context/last-sync.md"
        TOUCHED_FILES+=(".agents/context/last-sync.md")
    fi
    rm -f "$NEW_LAST_SYNC"

    # El manifiesto del satélite lo genera esta sync listando lo entregado:
    # activos del manifiesto del core que existen en el satélite tras sincronizar.
    # Así audit-child caza un activo que desaparezca después, sin falsos
    # críticos por activos que esta sync no entrega.
    if [ -f "$AGENT_OS_PATH/scripts/agent/assets-manifest.txt" ]; then
        NEW_MANIFEST=$(mktemp)
        {
            echo "[active]"
            in_active=false
            while IFS= read -r mline || [ -n "$mline" ]; do
                mline=$(echo "$mline" | xargs)
                case "$mline" in
                    "[active]") in_active=true; continue ;;
                    "[deprecated]") in_active=false; continue ;;
                    ""|"#"*) continue ;;
                esac
                if [ "$in_active" = true ]; then
                    rel="$mline"
                    case "$mline" in
                        scripts/agent/assets-manifest.txt) rel=".agents/context/assets-manifest.txt" ;;
                        .agents/rules/global/*) rel=".agents/rules/$(basename "$mline")" ;;
                    esac
                    if [ -e "$TARGET_PROJECT/$rel" ]; then echo "$mline"; fi
                fi
            done < "$AGENT_OS_PATH/scripts/agent/assets-manifest.txt"
        } > "$NEW_MANIFEST"
        if [ ! -f "$TARGET_PROJECT/.agents/context/assets-manifest.txt" ] || ! cmp -s "$NEW_MANIFEST" "$TARGET_PROJECT/.agents/context/assets-manifest.txt"; then
            cp "$NEW_MANIFEST" "$TARGET_PROJECT/.agents/context/assets-manifest.txt"
            echo "  Sincronizando manifiesto de assets..."
            TOUCHED_FILES+=(".agents/context/assets-manifest.txt")
        fi
        rm -f "$NEW_MANIFEST"
    fi
else
    echo "  [dry-run] marcas de contexto omitidas (last-sync.md, changelog.md, assets-manifest.txt)."
fi

# ==============================================================================
# DETECCIÓN Y GESTIÓN DE ARCHIVOS DEPRECADOS
# ==============================================================================
MANIFEST_FILE="$AGENT_OS_PATH/scripts/agent/assets-manifest.txt"
DEPRECATED_FILES=()
DEPRECATED_MOTIVES=()

if [ -f "$MANIFEST_FILE" ]; then
    in_deprecated=false
    while IFS= read -r line || [ -n "$line" ]; do
        line=$(echo "$line" | xargs)
        if [ "$line" = "[deprecated]" ]; then
            in_deprecated=true
            continue
        elif [[ "$line" =~ ^\[.*\]$ ]]; then
            in_deprecated=false
            continue
        fi
        
        if [ "$in_deprecated" = "true" ]; then
            if [[ -z "$line" || "$line" =~ ^# ]]; then
                continue
            fi
            read -r _ dep_file dep_motive <<< "$line" || true
            if [ -n "$dep_file" ]; then
                DEPRECATED_FILES+=("$dep_file")
                DEPRECATED_MOTIVES+=("$dep_motive")
            fi
        fi
    done < "$MANIFEST_FILE"
fi

DETECTED_DEPRECATED=()
DETECTED_MOTIVES=()
for i in "${!DEPRECATED_FILES[@]}"; do
    dep_file="${DEPRECATED_FILES[$i]}"
    dep_motive="${DEPRECATED_MOTIVES[$i]}"
    if [ -f "$TARGET_PROJECT/$dep_file" ]; then
        DETECTED_DEPRECATED+=("$dep_file")
        DETECTED_MOTIVES+=("$dep_motive")
    fi
done

if [ "${#DETECTED_DEPRECATED[@]}" -gt 0 ]; then
    if [ "$CLEANUP" = "false" ]; then
        echo ""
        echo "⚠️  ARCHIVOS DEPRECADOS DETECTADOS en este proyecto:"
        for i in "${!DETECTED_DEPRECATED[@]}"; do
            echo "    - ${DETECTED_DEPRECATED[$i]} (${DETECTED_MOTIVES[$i]})"
        done
        echo ""
        echo "Estos archivos ya no forman parte de agent-os."
        echo "Si no los usas, puedes eliminarlos con:"
        echo "    bash scripts/agent/sync.sh $TARGET_PROJECT --cleanup"
        echo ""
    else
        if [ "$DRY_RUN" = true ]; then
            echo "  [dry-run] Archivos deprecados que se eliminarían con --cleanup:"
            for i in "${!DETECTED_DEPRECATED[@]}"; do
                echo "    - ${DETECTED_DEPRECATED[$i]}"
            done
        else
            if [ "$FORCE" = "false" ] && [ ! -t 0 ]; then
                echo "❌ ERROR: El entorno no es interactivo y no se ha especificado el flag --force para --cleanup." >&2
                echo "💡 Guía: bash scripts/agent/sync.sh $TARGET_PROJECT --cleanup --force" >&2
                exit 1
            fi
            
            for i in "${!DETECTED_DEPRECATED[@]}"; do
                dep_file="${DETECTED_DEPRECATED[$i]}"
                full_path="$TARGET_PROJECT/$dep_file"
                if [ -f "$full_path" ]; then
                    confirm="n"
                    if [ "$FORCE" = "true" ]; then
                        confirm="s"
                    else
                        echo ""
                        echo "Primeras 5 líneas de $dep_file:"
                        head -n 5 "$full_path"
                        echo "--------------------------------------"
                        echo -n "¿Eliminar $dep_file? (s/N): "
                        read -r confirm || confirm="n"
                    fi
                    
                    confirm=$(echo "$confirm" | tr '[:upper:]' '[:lower:]')
                    if [ "$confirm" = "s" ] || [ "$confirm" = "si" ]; then
                        if git -C "$TARGET_PROJECT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
                            git -C "$TARGET_PROJECT" rm -f "$dep_file" >/dev/null 2>&1 || true
                        fi
                        rm -f "$full_path"
                        echo "✅ Eliminado: $dep_file"
                        TOUCHED_FILES+=("$dep_file")
                    else
                        echo "Omitido: $dep_file"
                    fi
                fi
            done
        fi
    fi
fi

# ==============================================================================
# NIVEL 1 & 2: RESUMEN DE CAMBIOS, SNIPPET Y COMMIT OPT-IN
# ==============================================================================
UNIQUE_TOUCHED=()
if [ "${#TOUCHED_FILES[@]}" -gt 0 ]; then
    while IFS= read -r f; do
        [ -n "$f" ] && UNIQUE_TOUCHED+=("$f")
    done < <(printf "%s\n" "${TOUCHED_FILES[@]}" | sort -u)
fi

IS_GIT_REPO=false
TARGET_BRANCH=""
if git -C "$TARGET_PROJECT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    IS_GIT_REPO=true
    TARGET_BRANCH=$(git -C "$TARGET_PROJECT" branch --show-current 2>/dev/null || true)
    [ -z "$TARGET_BRANCH" ] && TARGET_BRANCH="HEAD (detached)"
fi

if [ "$DRY_RUN" = true ]; then
    if [ "$COMMIT" = true ]; then
        if [ "$IS_GIT_REPO" = true ]; then
            echo "  [dry-run] commit: se crearía commit atómico local en [$TARGET_BRANCH] con mensaje 'chore(agent-os): sync core assets ($CORE_SHA)'"
        else
            echo "  [dry-run] commit: omitido porque el destino no es un repositorio git."
        fi
    fi
    echo ""
    echo "=============================================================================="
    echo "📋 RESUMEN DE SIMULACIÓN DE ACTUALIZACIÓN (--dry-run)"
    echo "=============================================================================="
    echo "✨ Archivos nuevos a crear (${#DRY_RUN_CREATE[@]}):"
    for f in "${DRY_RUN_CREATE[@]}"; do
        echo "    + $f"
    done
    echo "🔄 Archivos a actualizar/revisar (${#DRY_RUN_MODIFY[@]}):"
    for f in "${DRY_RUN_MODIFY[@]}"; do
        echo "    ~ $f"
    done
    if [ "${#DETECTED_DEPRECATED[@]}" -gt 0 ]; then
        echo "🗑️  Archivos deprecados a limpiar con --cleanup (${#DETECTED_DEPRECATED[@]}):"
        for f in "${DETECTED_DEPRECATED[@]}"; do
            echo "    - $f"
        done
    fi
    TOTAL_PENDING=$((${#DRY_RUN_CREATE[@]} + ${#DRY_RUN_MODIFY[@]} + ${#DETECTED_DEPRECATED[@]}))
    echo "------------------------------------------------------------------------------"
    if [ "$TOTAL_PENDING" -eq 0 ]; then
        echo "ℹ️  Sin cambios pendientes: el proyecto ya cuenta con todos los assets del core al día."
    else
        echo "Total activos impactados: $TOTAL_PENDING (Nuevos: ${#DRY_RUN_CREATE[@]}, Modificados: ${#DRY_RUN_MODIFY[@]}, Deprecados: ${#DETECTED_DEPRECATED[@]})"
    fi
    echo "✅ [DRY-RUN] Simulación completada sin escrituras en disco."
else
    if [ "${#UNIQUE_TOUCHED[@]}" -eq 0 ]; then
        echo "ℹ️  Sin cambios en archivos gestionados: el proyecto destino ya está al día."
    else
        if [ "$IS_GIT_REPO" = true ]; then
            echo ""
            echo "=============================================================================="
            echo "📋 RESUMEN DE CAMBIOS EN ARCHIVOS GESTIONADOS"
            echo "=============================================================================="
            echo "🌿 Rama actual en satélite: $TARGET_BRANCH"
            echo "📁 Archivos modificados (${#UNIQUE_TOUCHED[@]}):"
            for f in "${UNIQUE_TOUCHED[@]}"; do
                echo "    - $f"
            done
            COMMIT_FILES=()
            for f in "${UNIQUE_TOUCHED[@]}"; do
                if git -C "$TARGET_PROJECT" check-ignore -q "$f" 2>/dev/null; then
                    continue
                fi
                if [ ! -e "$TARGET_PROJECT/$f" ]; then
                    if git -C "$TARGET_PROJECT" diff --cached --name-only 2>/dev/null | grep -qx "$f"; then
                        continue
                    fi
                fi
                COMMIT_FILES+=("$f")
            done

            echo ""
            echo "💡 Snippet para commit manual:"
            echo "    git -C \"$TARGET_PROJECT\" add -- ${COMMIT_FILES[*]}"
            echo "    git -C \"$TARGET_PROJECT\" commit -m \"chore(agent-os): sync core assets ($CORE_SHA)\""
            echo "=============================================================================="
            echo ""

            if [ "$COMMIT" = true ]; then
                if [ "${#COMMIT_FILES[@]}" -gt 0 ]; then
                    echo "🔄 Creando commit local atómico en satélite..."
                    git -C "$TARGET_PROJECT" add -- "${COMMIT_FILES[@]}"
                    git -C "$TARGET_PROJECT" commit -m "chore(agent-os): sync core assets ($CORE_SHA)"
                    SYNC_COMMIT_SHA=$(git -C "$TARGET_PROJECT" rev-parse --short HEAD 2>/dev/null || echo "ok")
                    echo "✅ Commit local atómico creado en satélite [$TARGET_BRANCH]: $SYNC_COMMIT_SHA"
                else
                    echo "ℹ️  Todos los archivos modificados están ignorados por .gitignore. Omitiendo commit."
                fi
            fi
        fi
    fi
    if [ "${#SKIPPED_CUSTOMIZED_FILES[@]}" -gt 0 ]; then
        echo ""
        echo "⚠️  ARCHIVOS CON PERSONALIZACIÓN LOCAL NO ACTUALIZADOS (${#SKIPPED_CUSTOMIZED_FILES[@]}):"
        for sk in "${SKIPPED_CUSTOMIZED_FILES[@]}"; do
            echo "  - $sk"
        done
        echo "💡 Opciones para el operador / agente:"
        echo "  1. Ver diff contra el core:  diff -u \"$AGENT_OS_PATH/<archivo>\" \"$TARGET_PROJECT/<archivo>\""
        echo "  2. Promover mejora al core:  bash scripts/agent/contribute.sh . <archivo> --<tipo> --signal"
        echo "  3. Sobrescribir con el core: bash scripts/agent/sync.sh . --force"
    fi
    if [ "${#SKIPPED_CUSTOMIZED_FILES[@]}" -gt 0 ]; then
        echo "⚠️  Sincronización parcial: ${#SKIPPED_CUSTOMIZED_FILES[@]} activo(s) pendiente(s); last-sync.md no avanzó."
        exit 3
    fi
    echo "✅ Sincronización completada."
fi
