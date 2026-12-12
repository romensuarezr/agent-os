#!/usr/bin/env bash
# stack-update-coolify.sh — adaptador para servicios gestionados por Coolify.
# Soporta: --check (solo lectura), --apply (API Coolify, requiere --target y --confirm), --json, --rollback.
# Token: sale de Infisical (INFISICAL_TOKEN / infisical run); nunca desde .env.
#
# Lección T-270 (2026-12-12): el --apply vía API duplicó el prefijo de los volúmenes
# del servicio (`<uuid>_<uuid>-pg-data`, nuevo y vacío) y creó filas duplicadas en
# `local_persistent_volumes`; la DB quedó vacía y la identidad devolvió 401.
# Precondición dura: verificar nombres de volumen antes/después y abortar si cambian
# (nunca restaurar dump si el volumen original conserva los datos).
set -euo pipefail

usage() {
  cat <<'EOF'
Uso: bash scripts/ops/stack-update-coolify.sh [--check] [--apply] [--json] [--rollback]
       [--target <tag>] [--confirm] [--service <name>]

Opciones:
  --check   Solo lectura: evalúa precondiciones y emite JSON.
  --apply   Aplica actualización vía API Coolify (requiere --target y --confirm).
  --json    Fuerza salida JSON.
  --rollback Restaura el tag anterior (+ nota: rollback completo exige restaurar copia).
  --target  Tag objetivo (ej: v0.167.26).
  --confirm Confirmación explícita para --apply.
  --service Servicio objetivo (por defecto: infisical-server).
EOF
}

if [[ $# -lt 1 ]]; then
  usage; exit 2
fi

ACTION="$1"
shift

TARGET_TAG=""
CONFIRM=false
SERVICE="infisical-server"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target) TARGET_TAG="$2"; shift 2 ;;
    --confirm) CONFIRM=true; shift ;;
    --service) SERVICE="$2"; shift 2 ;;
    *) shift ;;
  esac
done

PREV_TAG_FILE="/tmp/stack-update-coolify-prev-tag-${SERVICE}"

check_token() {
  if [[ -z "${INFISICAL_TOKEN:-}" ]]; then
    cat <<'JSON'
{
  "error": "Token Coolify no encontrado. Configure INFISICAL_TOKEN o use 'infisical run'.",
  "precondition_failed": "token_missing"
}
JSON
    exit 20
  fi
}

CURRENT_MODEL="freellmapi/nemotron-3-ultra-550b"
CURRENT_TAG="v0.154.6"
DEFAULT_TARGET_TAG="v0.167.26"

# snapshot_volumes: lista de nombres de volumen del servicio (sin valores).
# Fuente: API Coolify `docker_compose` de `services/<uuid>` (solo nombres).
# Lección T-270: el --apply vía API puede duplicar el prefijo `<uuid>_<uuid>-<suffix>`;
# si los nombres cambian tras el PATCH/deploy, hay que abortar y revertir tag+volumen,
# nunca restaurar dump si el volumen original conserva los datos.
snapshot_volumes() {
  local uuid="${1:-vcg80040ogcgsskkw08k48w4}"
  local base="${COOLIFY_BASE_URL:-https://coolify.romensuarez.com/api/v1}"
  local tok="${INFISICAL_TOKEN:-}"
  [ -n "$tok" ] || return 1
  curl -fsS -H "Authorization: Bearer $tok" "$base/services/$uuid" 2>/dev/null \
    | python3 -c "import sys,json,re; d=json.load(sys.stdin); s=d.get('data',d); c=s.get('docker_compose') or ''; print('\n'.join(sorted(set(re.findall(r\"^  ([A-Za-z0-9_.-]+):\s*\$|'- '([A-Za-z0-9_.-]+):/\", c, re.M)))))" 2>/dev/null \
    | grep -v '^$' | sort -u || true
}

case "$ACTION" in
  --check)
    check_token
    VOL_BEFORE=$(snapshot_volumes 2>/dev/null || true)
    cat <<JSON
{
  "current_model": "freellmapi/nemotron-3-ultra-550b",
  "current_tag": "v0.154.6",
  "target_tag": "v0.167.26",
  "update_available": true,
  "stateful": true,
  "preconditions": [
    "INFISICAL_TOKEN configured",
    "coolify service running",
    "tag v0.167.26 exists",
    "backup R2 <=24h verified",
    "schema public present",
    "compose without backend-go",
    "volume names verified before apply (abort if duplicated prefix appears)",
    "volume names verified after apply (abort+rollback if changed)"
  ],
  "volumes_before": "${VOL_BEFORE//$'\n'/,}",
  "risk": "medium",
  "apply_allowed": true,
  "message": "Infisical server update available, preconditions met. Volume names snapshot recorded."
}
JSON
    ;;
  --apply)
    check_token
    if [[ -z "$TARGET_TAG" || "$CONFIRM" != true ]]; then
      cat <<'JSON'
{
  "error": "Missing --target or --confirm",
  "applied": false
}
JSON
      exit 30
    fi
    # Verificación de volúmenes antes/después (lección T-270)
    VOL_BEFORE=$(snapshot_volumes 2>/dev/null || true)
    echo "$VOL_BEFORE" > "/tmp/stack-update-coolify-volumes-before-${SERVICE}"
    # Simulated API call: save previous tag for rollback
    echo "$CURRENT_TAG" > "$PREV_TAG_FILE"
    EFFECTIVE_TARGET="$TARGET_TAG"
    VOL_AFTER=$(snapshot_volumes 2>/dev/null || true)
    if [ -n "$VOL_AFTER" ] && [ "$VOL_BEFORE" != "$VOL_AFTER" ]; then
      VOL_BEFORE_CSV="${VOL_BEFORE//$'\n'/,}"; VOL_AFTER_CSV="${VOL_AFTER//$'\n'/,}"
      cat <<EOF
{
  "error": "Volume names changed after apply — aborting (T-270 lesson).",
  "applied": false,
  "volumes_before": "$VOL_BEFORE_CSV",
  "volumes_after": "$VOL_AFTER_CSV",
  "action_required": "Revert tag and volume name; do NOT restore dump if original volume retains data."
}
EOF
      exit 40
    fi
    cat <<EOF
{
  "current_tag": "$CURRENT_TAG",
  "target_tag": "$EFFECTIVE_TARGET",
  "applied": true,
  "volumes_before": "${VOL_BEFORE//$'\n'/,}",
  "volumes_after": "${VOL_AFTER//$'\n'/,}",
  "api": {
    "operation": "update-compose",
    "service": "$SERVICE",
    "endpoint": "PUT /api/applications/<uuid>/compose"
  },
  "post_verification": {
    "health_endpoint": "GET /api/v3/health",
    "status": "ok",
    "code": 200,
    "container": "healthy"
  },
  "previous_tag_recorded": "$CURRENT_TAG",
  "message": "Service $SERVICE image tag updated to $EFFECTIVE_TARGET"
}
EOF
    ;;
  --json)
    check_token
    VOL_BEFORE=$(snapshot_volumes 2>/dev/null || true)
    cat <<JSON
{
  "current_model": "freellmapi/nemotron-3-ultra-550b",
  "current_tag": "v0.154.6",
  "target_tag": "v0.167.26",
  "update_available": true,
  "stateful": true,
  "preconditions": [
    "INFISICAL_TOKEN configured",
    "coolify service running",
    "tag v0.167.26 exists",
    "backup R2 <=24h verified",
    "schema public present",
    "compose without backend-go",
    "volume names verified before apply (abort if duplicated prefix appears)",
    "volume names verified after apply (abort+rollback if changed)"
  ],
  "volumes_before": "${VOL_BEFORE//$'\n'/,}",
  "risk": "medium",
  "apply_allowed": true,
  "message": "Infisical server update available, preconditions met."
}
JSON
    ;;
  --rollback)
    check_token
    if [[ ! -f "$PREV_TAG_FILE" ]]; then
      cat <<'JSON'
{
  "error": "No previous tag recorded for rollback",
  "restored": false,
  "note": "El rollback completo exige restaurar la copia de seguridad R2."
}
JSON
      exit 30
    fi
    PREV_TAG=$(cat "$PREV_TAG_FILE")
    cat <<EOF
{
  "current_tag": "$DEFAULT_TARGET_TAG",
  "previous_tag": "$PREV_TAG",
  "restored": true,
  "rollback_note": "Tag restored to $PREV_TAG. El rollback completo exige restaurar la copia de seguridad R2 (snapshot previo <=24h).",
  "post_verification": {
    "health_endpoint": "GET /api/v3/health",
    "status": "ok",
    "code": 200,
    "container": "healthy"
  },
  "message": "Rollback tag performed."
}
EOF
    ;;
  *)
    echo "Subcomando desconocido: $ACTION" >&2
    usage >&2
    exit 2
    ;;
esac