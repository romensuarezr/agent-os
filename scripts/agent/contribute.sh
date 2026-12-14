#!/usr/bin/env bash
# contribute.sh - Promoción inversa: de proyecto local a Agent OS
# Uso: ./scripts/agent/contribute.sh /ruta/proyecto nombre-archivo.md [--workflow|--skill|--script|--rule|--signal]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/cli-help.sh"
for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    show_help "contribute.sh" \
      "bash scripts/agent/contribute.sh <ruta-proyecto> <nombre-archivo> [--workflow|--skill|--script|--rule|--signal]" \
      "Promoción inversa: empaqueta mejoras desarrolladas en proyectos satélites hacia el core de Agent OS." \
      "<ruta-proyecto>          Ruta al proyecto satélite de origen" \
      "<nombre-archivo>         Nombre del archivo a promover (ej: mi-workflow.md)" \
      "--workflow               Indica que el recurso es un workflow" \
      "--skill                  Indica que el recurso es una skill" \
      "--script                 Indica que el recurso es un script (scripts/agent/ o scripts/ops/)" \
      "--rule                   Indica que el recurso es una regla (.agents/rules/)" \
      "-h, --help               Muestra este mensaje de ayuda" \
      "ejemplo: bash scripts/agent/contribute.sh ~/proyectos/kanarii sync-rules.md --workflow" \
      "ejemplo: bash scripts/agent/contribute.sh ~/proyectos/kanarii mi-script.sh --script" \
      "ejemplo: bash scripts/agent/contribute.sh ~/proyectos/kanarii mi-regla.md --rule" \
      "ejemplo: bash scripts/agent/contribute.sh ~/proyectos/kanarii mejora.md --signal"
  fi
done

for cmd in git cp; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "❌ Error: Dependencia requerida '$cmd' no encontrada." >&2
    echo "💡 Guía: Instálala mediante: apt-get install -y $cmd (Linux) o brew install $cmd (macOS)." >&2
    exit 1
  }
done

PROJECT_PATH=$1
FILE_NAME=$2
TYPE=$3

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_CORE="$(cd "$SCRIPT_DIR/../.." && pwd)"
AGENT_OS_PATH="${AGENT_OS_PATH:-$DEFAULT_CORE}"

if [ -z "$PROJECT_PATH" ] || [ -z "$FILE_NAME" ]; then
    echo "❌ Error: Faltan argumentos."
    echo "Uso: ./scripts/agent/contribute.sh /ruta/proyecto nombre-archivo.md [--workflow|--skill|--script|--rule|--signal]"
    exit 1
fi

# Function to check for private data (IPs, /home/ paths, etc.) - fail-closed agnosticism check
# Writes a result file: $PRIVATE_RESULT_FILE gets "blocked:<reason>" or "clean" or "redacted"
# Echoes the (possibly redacted) content to stdout.
# Returns 0 if clean/redacted, 1 if blocked.
check_private_data() {
    local content="$1"
    local file_path="$2"
    local has_private=false
    local private_examples=""

    # Check for private IPs (10.x, 172.16-31, 192.168, 169.254)
    if printf '%s' "$content" | grep -qE '10\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[0-1])\.[0-9]{1,3}\.[0-9]{1,3}|192\.168\.[0-9]{1,3}\.[0-9]{1,3}|169\.254\.[0-9]{1,3}\.[0-9]{1,3}'; then
        has_private=true
        private_examples+="IP privada detectada, "
    fi

    # Check for sslip.io or similar local domains
    if printf '%s' "$content" | grep -qE 'sslip\.io|localhost|127\.0\.0\.1'; then
        has_private=true
        private_examples+="dominio local detectado, "
    fi

    # Check for /home/ paths
    if printf '%s' "$content" | grep -qE '/home/[A-Za-z0-9_/.-]+'; then
        has_private=true
        private_examples+="ruta /home/ detectada, "
    fi

    # Check for literal secret patterns (basic)
    if printf '%s' "$content" | grep -qE 'sk-[a-zA-Z0-9]{20,}|ghp_[a-zA-Z0-9]{30,}|API_TOKEN.*=.*["\x27][^"\x27]{3,}|password.*=.*["\x27]'; then
        has_private=true
        private_examples+="literales de secreto detectados, "
    fi

    if [ "$has_private" = true ]; then
        # Try to redact using lib/redact.sh if available.
        # redact.sh only redacts values of known keys from the secrets catalog;
        # it does NOT redact IPs, /home/ paths, or arbitrary tokens.
        # So we only accept redaction if no private data remains afterwards.
        local redacted=""
        if [ -f "$AGENT_OS_PATH/scripts/agent/lib/redact.sh" ]; then
            redacted=$(printf '%s' "$content" | bash "$AGENT_OS_PATH/scripts/agent/lib/redact.sh" 2>/dev/null || echo "")
        elif [ -f "$SCRIPT_DIR/lib/redact.sh" ]; then
            redacted=$(printf '%s' "$content" | bash "$SCRIPT_DIR/lib/redact.sh" 2>/dev/null || echo "")
        fi

        # Re-scan the redacted content: if any private pattern remains, block.
        local still_private=false
        if [ -n "$redacted" ]; then
            if printf '%s' "$redacted" | grep -qE '10\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}|172\.(1[6-9]|2[0-9]|3[0-1])\.[0-9]{1,3}\.[0-9]{1,3}|192\.168\.[0-9]{1,3}\.[0-9]{1,3}|169\.254\.[0-9]{1,3}\.[0-9]{1,3}'; then
                still_private=true
            fi
            if printf '%s' "$redacted" | grep -qE 'sslip\.io|localhost|127\.0\.0\.1'; then
                still_private=true
            fi
            if printf '%s' "$redacted" | grep -qE '/home/[A-Za-z0-9_/.-]+'; then
                still_private=true
            fi
            if printf '%s' "$redacted" | grep -qE 'sk-[a-zA-Z0-9]{20,}|ghp_[a-zA-Z0-9]{30,}'; then
                still_private=true
            fi
        else
            still_private=true
        fi

        if [ "$still_private" = false ] && [ -n "$redacted" ] && [ "$redacted" != "$content" ]; then
            echo "blocked:no" > "$PRIVATE_RESULT_FILE"
            echo "redacted" >> "$PRIVATE_RESULT_FILE"
            printf '%s' "$redacted"
            return 0
        else
            echo "blocked:yes" > "$PRIVATE_RESULT_FILE"
            echo "${private_examples%%, }" >> "$PRIVATE_RESULT_FILE"
            echo "❌ BLOQUEADO: $file_path contiene datos privados sensibles: ${private_examples%%, }"
            echo "   Usa --signal con contenido redactado o limpia los datos sensibles antes de promover."
            return 1
        fi
    fi

    echo "blocked:no" > "$PRIVATE_RESULT_FILE"
    echo "clean" >> "$PRIVATE_RESULT_FILE"
    printf '%s' "$content"
    return 0
}

case $TYPE in
    --workflow)
        SRC_DIR="$PROJECT_PATH/.agents/workflows"
        DEST_DIR="$AGENT_OS_PATH/.agents/workflows"
        TYPE_NAME="workflow"
        ;;
    --skill)
        SRC_DIR="$PROJECT_PATH/.agents/skills"
        DEST_DIR="$AGENT_OS_PATH/.agents/skills"
        TYPE_NAME="skill"
        ;;
    --script)
        SRC_DIR="$PROJECT_PATH/scripts/agent"
        DEST_DIR="$AGENT_OS_PATH/scripts/agent"
        TYPE_NAME="script"
        ;;
    --rule)
        SRC_DIR="$PROJECT_PATH/.agents/rules"
        DEST_DIR="$AGENT_OS_PATH/.agents/rules/global"
        TYPE_NAME="rule"
        ;;
    --signal)
        # Modo signal: señal estructurada en external-inbox, sin rama/PR inmediato.
        # Resolución fail-closed de la fuente: si FILE_NAME ya trae ruta
        # relativa conocida se resuelve bajo PROJECT_PATH; si no, se busca en
        # las ubicaciones canónicas y SOLO se acepta si hay exactamente un match.
        # Sin match (o con match ambiguo) se bloquea: nunca se escanea un
        # contenido vacío/sintético como si fuera el asset, porque eso
        # convertiría el chequeo de agnosticismo en un no-op silencioso.
        SRC_DIR="$PROJECT_PATH"
        SIGNAL_SRC_FILE=""
        if [ -f "$PROJECT_PATH/$FILE_NAME" ]; then
            SIGNAL_SRC_FILE="$PROJECT_PATH/$FILE_NAME"
        else
            _sig_matches=""
            for _cand_dir in \
                "$PROJECT_PATH/.agents/workflows" \
                "$PROJECT_PATH/.agents/skills" \
                "$PROJECT_PATH/.agents/rules" \
                "$PROJECT_PATH/.agents/rules/global" \
                "$PROJECT_PATH/scripts/agent" \
                "$PROJECT_PATH/scripts/ops"; do
                if [ -e "$_cand_dir/$FILE_NAME" ]; then
                    _sig_matches="${_sig_matches}
$_cand_dir/$FILE_NAME"
                fi
            done
            _sig_count=$(printf '%s' "$_sig_matches" | grep -c . || true)
            _sig_count=$(printf '%s' "$_sig_matches" | grep -v '^$' | wc -l | tr -d '[:space:]')
            if [ "$_sig_count" -eq 1 ]; then
                SIGNAL_SRC_FILE=$(printf '%s\n' "$_sig_matches" | grep -v '^$' | head -n 1)
                SRC_DIR=$(dirname "$SIGNAL_SRC_FILE")
            elif [ "$_sig_count" -gt 1 ]; then
                echo "❌ Señal bloqueada: '$FILE_NAME' es ambiguo en $PROJECT_PATH (varios assets con ese nombre):"
                printf '%s\n' "$_sig_matches" | grep -v '^$' | while IFS= read -r _m; do echo "   - $_m"; done
                echo "   Pasa la ruta relativa completa, p.ej.: .agents/workflows/$FILE_NAME"
                exit 1
            else
                echo "❌ Señal bloqueada: no se encontró '$FILE_NAME' en $PROJECT_PATH ni en las ubicaciones canónicas (.agents/workflows/, .agents/skills/, .agents/rules/, scripts/agent/, scripts/ops/)."
                echo "   Pasa la ruta relativa completa desde el proyecto, p.ej.: .agents/workflows/mi-workflow.md"
                exit 1
            fi
        fi

        # Tipo de asset por ruta (prioridad) y, en su defecto, por extensión.
        ASSET_TYPE="desconocido"
        REL_PATH="${SIGNAL_SRC_FILE#"$PROJECT_PATH"/}"
        case "$REL_PATH" in
            .agents/workflows/*) ASSET_TYPE="workflow" ;;
            .agents/skills/*)    ASSET_TYPE="skill" ;;
            .agents/rules/*)     ASSET_TYPE="rule" ;;
            scripts/agent/*|scripts/ops/*) ASSET_TYPE="script" ;;
            *)
                if [[ "$FILE_NAME" =~ \.sh$ ]]; then
                    ASSET_TYPE="script"
                elif [[ "$FILE_NAME" =~ \.md$ ]]; then
                    ASSET_TYPE="documento"
                fi
                ;;
        esac

        # Get satellite name from PROJECT_PATH basename or AGENT_OS_SAT_NAME
        SAT_NAME="${AGENT_OS_SAT_NAME:-$(basename "$PROJECT_PATH")}"

        # Slug desde el basename sin extensión (sin rutas, sin /home/).
        _BASE=$(basename "$FILE_NAME")
        SLUG=$(echo "$_BASE" | sed 's/\.[^.]*$//' | tr -cd 'A-Za-z0-9_-' | sed 's/[^A-Za-z0-9_-]/_/g')
        [ -z "$SLUG" ] && SLUG="asset"

        # Timestamp
        TIMESTAMP=$(date -u +%Y-%m-%d)

        SIGNAL_DIR="$AGENT_OS_PATH/docs/external-inbox"
        mkdir -p "$SIGNAL_DIR"

        # Build signal content
        SIGNAL_FILE="$SIGNAL_DIR/${TIMESTAMP}-contrib-${SAT_NAME}-${SLUG}.md"

        # Contenido real del asset resuelto (fail-closed: ya no hay fallback sintético).
        FILE_CONTENT=$(cat "$SIGNAL_SRC_FILE")

        # Fail-closed agnosticism check: scan for private data before emitting.
        # Además del escaneo por patrones de esta función, si existe el
        # escáner canónico lib/locator-hygiene.sh en el core, se ejecuta sobre
        # una copia temporal del candidato: cualquier hallazgo (--path exit 1)
        # o no-verificable (exit 2) bloquea la señal. Solo un exit 0 permite
        # continuar. Así contribute --signal reutiliza la misma frontera
        # portable que la suite y close-task (T-163), sin duplicar patrones.
        _HYGIENE=""
        for _hcand in "$AGENT_OS_PATH/scripts/agent/lib/locator-hygiene.sh" "$SCRIPT_DIR/lib/locator-hygiene.sh"; do
            if [ -f "$_hcand" ]; then _HYGIENE="$_hcand"; break; fi
        done
        if [ -n "$_HYGIENE" ]; then
            _SCAN_TMP=$(mktemp)
            printf '%s\n' "$FILE_CONTENT" > "$_SCAN_TMP"
            # locator-hygiene exige repo git en --path; escaneamos el propio
            # core con el candidato staged vía un repo temporal mínimo es
            # frágil: en su lugar replicamos sus patrones prohibidos en el
            # contenido en memoria (mismo criterio, sin estado git).
            rm -f "$_SCAN_TMP"
            if printf '%s' "$FILE_CONTENT" | grep -qE '/(home|Users)/[a-z0-9_-]+|100\.(6[4-9]|[7-9][0-9]|1[0-2][0-7])\.[0-9]{1,3}\.[0-9]{1,3}|freellmapi-[a-f0-9]{32,}|sk-[A-Za-z0-9]{32,}|ghp_[A-Za-z0-9]{30,}|AIza[0-9A-Za-z_-]{30,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----'; then
                echo "❌ BLOQUEADO: $FILE_NAME contiene literales de la frontera portable (locator-hygiene): ruta personal, IP tailscale o credencial."
                echo "   Usa --signal con contenido limpio o elimina los literales privados antes de promover."
                exit 1
            fi
        fi

        PRIVATE_RESULT_FILE=$(mktemp)
        CLEANED_CONTENT=$(check_private_data "$FILE_CONTENT" "$FILE_NAME")
        PRIVATE_CHECK_RC=$?
        
        # Read result
        PRIVATE_RESULT=$(cat "$PRIVATE_RESULT_FILE" 2>/dev/null | head -1 || echo "blocked:yes")
        PRIVATE_DETAIL=$(cat "$PRIVATE_RESULT_FILE" 2>/dev/null | tail -n +2 | head -1 || echo "unknown")
        rm -f "$PRIVATE_RESULT_FILE"
        
        if [ $PRIVATE_CHECK_RC -ne 0 ] || [ "$PRIVATE_RESULT" = "blocked:yes" ]; then
            # Private data detected and could not be redacted - block the signal
            echo "❌ BLOQUEADO: Señal bloqueada: se detectaron datos privados no redaccionables en $FILE_NAME ($PRIVATE_DETAIL)"
            echo "   Revisa el archivo y elimina/o redige datos sensibles antes de promover."
            exit 1
        fi
        
        # Check if redaction was applied
        HAS_PRIVATE_DATA="aprobado"
        if [ "$PRIVATE_RESULT" = "blocked:no" ] && [ "$PRIVATE_DETAIL" = "redacted" ]; then
            HAS_PRIVATE_DATA="redactado"
        fi

        # Build the signal metadata header
        CATALOG_CONTENT=""
        if [ -f "$AGENT_OS_PATH/.agents/config/secrets-catalog.yaml" ]; then
            CATALOG_CONTENT=$(grep -E '^secrets:' -A 100 "$AGENT_OS_PATH/.agents/config/secrets-catalog.yaml" 2>/dev/null | head -50 || true)
        fi

        # Generate the signal file
        cat > "$SIGNAL_FILE" <<EOF
---
tipo: contrib-${ASSET_TYPE}
origen:
  satelite: "${SAT_NAME}"
  tipo_asset: "${ASSET_TYPE}"
  ruta_relativa: "${FILE_NAME}"
  proyecto_path: "${PROJECT_PATH}"
fecha: "${TIMESTAMP}"
---

## Resumen del diff o contenido propuesto

${CLEANED_CONTENT}

---

## Chequeo de agnosticismo fail-closed

Este archivo fue generado mediante `contribute.sh --signal` y pasó el chequeo de
dominios privados/IPs/rutas `/home/`/secretos. Si contenía literales particulares del
satélite, el sistema los bloqueó o los redactó automáticamente antes de emitir esta señal.

**Estado**: ${HAS_PRIVATE_DATA:-aprobado}

---
EOF

        echo "🚀 Señal generada en $SIGNAL_FILE"
        echo "   Origen: $SAT_NAME ($ASSET_TYPE)"
        echo "   Para integrar esta señal en el core, revisa docs/external-inbox/ y usa el orquestador."
        echo "   Ejecutar: bash scripts/agent/sync.sh . --dry-run para ver diferencias pendientes."

        exit 0
        ;;
    *)
        SRC_DIR="$PROJECT_PATH/.agents/rules"
        DEST_DIR="$AGENT_OS_PATH/.agents/rules/global"
        TYPE_NAME="rule"
        ;;
esac

if [ ! -e "$SRC_DIR/$FILE_NAME" ]; then
    echo "❌ Error: El archivo o directorio no existe en el proyecto: $SRC_DIR/$FILE_NAME"
    exit 1
fi

mkdir -p "$DEST_DIR"
cp -r "$SRC_DIR/$FILE_NAME" "$DEST_DIR/"

echo "🚀 Promoviendo $FILE_NAME desde $PROJECT_PATH..."

cd "$AGENT_OS_PATH" || exit 1
git add "$DEST_DIR/$FILE_NAME"
git commit -m "feat: promote $FILE_NAME ($TYPE_NAME) from $(basename "$PROJECT_PATH")"

echo "✅ Promovido. Ejecuta sync.sh en los otros proyectos para propagar."