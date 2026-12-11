#!/usr/bin/env bash
# omniroute-review.sh — resumen Markdown de solo lectura de OmniRoute.
#
# Recoge el estado/health del contenedor y sus logs de Docker de los
# últimos días, y genera un resumen con conteos de errores por código
# HTTP, menciones de compresión, fallbacks/cooldowns y las últimas
# líneas de error con cualquier token/clave redactado.
#
# Uso:
#   omniroute-review.sh [-o <fichero>] [--logs-file <fichero>]
#
# Variables de entorno:
#   OMNIROUTE_CONTAINER  Nombre del contenedor (defecto: omniroute)
#   OMNIROUTE_DAYS       Días de logs a recoger (defecto: 7)
#
# Solo lectura: no modifica el contenedor ni la configuración.
set -euo pipefail

CONTAINER="${OMNIROUTE_CONTAINER:-omniroute}"
DAYS="${OMNIROUTE_DAYS:-7}"
OUTPUT=""
LOGS_FILE=""

usage() {
  cat <<'EOF'
Uso: omniroute-review.sh [-o <fichero>] [--logs-file <fichero>]

Genera un resumen Markdown de OmniRoute a partir de los logs del
contenedor Docker (solo lectura).

Opciones:
  -o, --output <fichero>   Escribe el resumen en <fichero> (defecto: stdout)
      --logs-file <fichero> Lee los logs de <fichero> en vez de Docker
  -h, --help               Muestra esta ayuda

Variables de entorno:
  OMNIROUTE_CONTAINER  Nombre del contenedor (defecto: omniroute)
  OMNIROUTE_DAYS       Días de logs a recoger (defecto: 7)
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    -o|--output)
      [ $# -ge 2 ] || { echo "Falta el fichero tras $1" >&2; exit 2; }
      OUTPUT="$2"; shift 2 ;;
    --logs-file)
      [ $# -ge 2 ] || { echo "Falta el fichero tras $1" >&2; exit 2; }
      LOGS_FILE="$2"; shift 2 ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "Opción desconocida: $1" >&2; usage >&2; exit 2 ;;
  esac
done

case "$DAYS" in
  ''|*[!0-9]*) echo "OMNIROUTE_DAYS debe ser un entero: $DAYS" >&2; exit 2 ;;
esac

TMPDIR_WORK="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_WORK"' EXIT
RAW_LOGS="$TMPDIR_WORK/logs.txt"
REDACTED_LOGS="$TMPDIR_WORK/logs-redacted.txt"
CONTAINER_INFO=""

if [ -n "$LOGS_FILE" ]; then
  [ -r "$LOGS_FILE" ] || { echo "No se puede leer: $LOGS_FILE" >&2; exit 1; }
  cp "$LOGS_FILE" "$RAW_LOGS"
  CONTAINER_INFO="Logs leídos de fichero (\`$LOGS_FILE\`); sin datos del contenedor."
else
  command -v docker >/dev/null 2>&1 || {
    echo "docker no está disponible; usa --logs-file <fichero>" >&2; exit 1; }
  # Estado y health (solo lectura). Si el contenedor no existe, se anota
  # en el resumen en vez de abortar.
  if INSPECT="$(docker inspect \
      --format 'Estado: {{.State.Status}} | Health: {{if .State.Health}}{{.State.Health.Status}}{{else}}sin healthcheck{{end}} | Reinicios: {{.RestartCount}} | Imagen: {{.Config.Image}} | Iniciado: {{.State.StartedAt}}' \
      "$CONTAINER" 2>/dev/null)"; then
    CONTAINER_INFO="$INSPECT"
  else
    CONTAINER_INFO="Contenedor \`$CONTAINER\` no encontrado o sin acceso a Docker."
  fi
  docker logs --since "${DAYS}d" "$CONTAINER" >"$RAW_LOGS" 2>&1 || true
fi

# Redacción: oculta cualquier valor que parezca token/clave antes de que
# ninguna línea llegue al resumen.
sed -E \
  -e 's/(Bearer[[:space:]]+)[A-Za-z0-9._~+\/=-]+/\1[REDACTED]/g' \
  -e 's/((api[_-]?key|access[_-]?token|refresh[_-]?token|token|secret|password|passwd|authorization|cookie)[[:space:]]*[:=][[:space:]]*)[^[:space:],;"]+/\1[REDACTED]/Ig' \
  -e 's/(sk-[A-Za-z0-9_-]{8,})/[REDACTED]/g' \
  -e 's/(gh[pousr]_[A-Za-z0-9]{8,})/[REDACTED]/g' \
  -e 's/([A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,})/[REDACTED]/g' \
  "$RAW_LOGS" >"$REDACTED_LOGS"

count_matches() {
  # count_matches <patrón-ERE> — número de líneas que coinciden (0 si ninguna)
  grep -ciE "$1" "$REDACTED_LOGS" || true
}

TOTAL_LINES="$(wc -l <"$REDACTED_LOGS" | tr -d ' ')"
GENERATED_AT="$(date -u '+%Y-%m-%d %H:%M UTC')"

{
  echo "# OmniRoute: resumen de revisión"
  echo
  echo "- Generado: $GENERATED_AT"
  echo "- Contenedor: \`$CONTAINER\`"
  echo "- Ventana de logs: últimos $DAYS días"
  echo "- Líneas de log analizadas: $TOTAL_LINES"
  echo "- $CONTAINER_INFO"
  echo
  echo "## Errores por código HTTP"
  echo
  echo "| Código | Líneas |"
  echo "|---|---|"
  for code in 403 404 410 429 502 503 504; do
    # Código como palabra suelta para no contar cifras dentro de otros números.
    n="$(grep -cE "(^|[^0-9])${code}([^0-9]|\$)" "$REDACTED_LOGS" || true)"
    echo "| $code | $n |"
  done
  echo
  echo "## Actividad relevante"
  echo
  echo "| Concepto | Líneas |"
  echo "|---|---|"
  echo "| Compresión | $(count_matches 'compress|compresi') |"
  echo "| Fallback / failover | $(count_matches 'fallback|failover') |"
  echo "| Cooldown / enfriamiento | $(count_matches 'cooldown|enfriamiento') |"
  echo "| Rate limit / cuota | $(count_matches 'rate.?limit|quota|cuota') |"
  echo "| Circuit breaker | $(count_matches 'circuit.?breaker') |"
  echo "| Errores (error/failed/exception) | $(count_matches 'error|failed|exception') |"
  echo
  echo "## Últimas líneas de error (redactadas)"
  echo
  if grep -qiE 'error|failed|exception|(^|[^0-9])(403|404|410|429|502|503|504)([^0-9]|$)' "$REDACTED_LOGS"; then
    echo '```text'
    grep -iE 'error|failed|exception|(^|[^0-9])(403|404|410|429|502|503|504)([^0-9]|$)' \
      "$REDACTED_LOGS" | tail -n 30
    echo '```'
  else
    echo "Sin líneas de error en la ventana analizada."
  fi
  echo
  echo "## Notas para la revisión"
  echo
  echo "- Contrastar con el panel: ahorro de compresión, aciertos de caché y"
  echo "  errores por proveedor (ver docs/runbooks/omniroute-configuracion.md)."
  echo "- No cambiar configuración sin confirmación del usuario."
} >"$TMPDIR_WORK/summary.md"

if [ -n "$OUTPUT" ]; then
  cp "$TMPDIR_WORK/summary.md" "$OUTPUT"
  echo "Resumen escrito en $OUTPUT" >&2
else
  cat "$TMPDIR_WORK/summary.md"
fi
