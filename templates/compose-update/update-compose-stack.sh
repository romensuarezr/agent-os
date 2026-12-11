#!/usr/bin/env bash
# ==============================================================================
# update-compose-stack.sh — Agent OS
# Safe recurring updater for Docker Compose stacks.
#
# Flow per stack: compare image -> backup volume/config -> pull -> recreate ->
# health check -> automatic rollback (image + data) on failure.
#
# Config: /etc/agent-os/compose-update.conf, one stack per line:
#   stack|compose_dir|compose_file|service|container|image_ref|health_url|timeout_s
#
# Exit codes: 0 = updated or no-op | 1 = config/precondition error | 2 = failure
# ==============================================================================
set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:-/etc/agent-os/compose-update.conf}"
BACKUP_ROOT="${BACKUP_ROOT:-/var/backups/agent-os-updates}"
STATE_DIR="${STATE_DIR:-/var/lib/agent-os-compose-update}"
LOCK_FILE="${LOCK_FILE:-/run/agent-os-compose-update.lock}"
BACKUP_RETENTION="${BACKUP_RETENTION:-5}"
NOTIFY_ENV_FILE="${NOTIFY_ENV_FILE:-}"
HOSTNAME_SHORT="$(hostname -s 2>/dev/null || hostname)"

export HOME="${HOME:-/root}"

log() {
    printf '[%s] %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$*"
}

die() {
    log "ERROR: $*"
    exit 1
}

trim() {
    local value="$1"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    printf '%s' "$value"
}

require_root() {
    [[ "${EUID}" -eq 0 ]] || die "must run as root"
}

stack_backup_dir() {
    local stack="$1" timestamp="$2"
    printf '%s/%s/%s' "$BACKUP_ROOT" "$stack" "$timestamp"
}

backup_stack() {
    local stack="$1" compose_dir="$2" container="$3" image_ref="$4"
    local old_image_id="$5" timestamp="$6"
    local backup_dir volume_line volume_name mountpoint

    backup_dir="$(stack_backup_dir "$stack" "$timestamp")"
    mkdir -p "$backup_dir"
    chmod 700 "$BACKUP_ROOT" "$BACKUP_ROOT/$stack" "$backup_dir"

    {
        printf 'stack=%s\n' "$stack"
        printf 'compose_dir=%s\n' "$compose_dir"
        printf 'container=%s\n' "$container"
        printf 'image_ref=%s\n' "$image_ref"
        printf 'old_image_id=%s\n' "$old_image_id"
        printf 'timestamp=%s\n' "$timestamp"
    } > "$backup_dir/metadata.conf"

    tar -czf "$backup_dir/compose-dir.tgz" --numeric-owner -C "$compose_dir" . \
        || return 1

    : > "$backup_dir/volumes.list"
    while IFS='|' read -r volume_name _destination; do
        [[ -n "$volume_name" ]] || continue
        mountpoint="$(docker volume inspect -f '{{.Mountpoint}}' "$volume_name" 2>/dev/null)" || {
            log "cannot inspect volume $volume_name"
            return 1
        }
        tar -czf "$backup_dir/volume-${volume_name//\//_}.tgz" --numeric-owner -C "$mountpoint" . \
            || return 1
        printf '%s|%s\n' "$volume_name" "$mountpoint" >> "$backup_dir/volumes.list"
    done < <(docker inspect -f '{{range .Mounts}}{{if eq .Type "volume"}}{{.Name}}|{{.Destination}}{{println}}{{end}}{{end}}' "$container")

    log "backup stored at $backup_dir"
    return 0
}

prune_backups() {
    local stack="$1" stack_dir="$BACKUP_ROOT/$stack"
    [[ -d "$stack_dir" ]] || return 0
    find "$stack_dir" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' \
        | sort -rn \
        | tail -n +"$((BACKUP_RETENTION + 1))" \
        | cut -d' ' -f2- \
        | while IFS= read -r old; do
            [[ -n "$old" ]] && rm -rf -- "$old"
        done
}

restore_volumes() {
    local backup_dir="$1" volume_line volume_name mountpoint archive
    [[ -f "$backup_dir/volumes.list" ]] || return 0

    while IFS='|' read -r volume_name mountpoint; do
        [[ -n "$volume_name" ]] || continue
        archive="$backup_dir/volume-${volume_name//\//_}.tgz"
        [[ -f "$archive" ]] || {
            log "missing volume backup $archive"
            return 1
        }
        [[ "$mountpoint" == /var/lib/docker/volumes/*/_data ]] || {
            log "refusing to restore unexpected mountpoint: $mountpoint"
            return 1
        }
        find "$mountpoint" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} + || return 1
        tar -xzf "$archive" --numeric-owner -C "$mountpoint" || return 1
        log "restored volume $volume_name"
    done < "$backup_dir/volumes.list"
    return 0
}

container_running() {
    [[ "$(docker inspect -f '{{.State.Status}}' "$1" 2>/dev/null || true)" == "running" ]]
}

container_healthy() {
    local status
    status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$1" 2>/dev/null || true)"
    [[ "$status" == "healthy" || "$status" == "none" ]]
}

http_healthy() {
    local url="$1"
    [[ -z "$url" ]] && return 0
    curl -fsS --max-time 5 "$url" >/dev/null 2>&1
}

wait_healthy() {
    local container="$1" url="$2" timeout="$3"
    local deadline=$(( $(date +%s) + timeout ))

    while (( $(date +%s) < deadline )); do
        if container_running "$container" && container_healthy "$container" && http_healthy "$url"; then
            return 0
        fi
        sleep 2
    done
    return 1
}

notify_failure() {
    local stack="$1" reason="$2"
    [[ -n "$NOTIFY_ENV_FILE" && -f "$NOTIFY_ENV_FILE" ]] || return 0

    (
        set -a
        # shellcheck disable=SC1090
        source "$NOTIFY_ENV_FILE"
        set +a
        python3 - "$stack" "$reason" "$HOSTNAME_SHORT" <<'PY'
import os
import smtplib
import ssl
import sys
from email.message import EmailMessage

stack, reason, host = sys.argv[1], sys.argv[2], sys.argv[3]
required = ("BREVO_SMTP_HOST", "BREVO_SMTP_USER", "BREVO_SMTP_KEY", "MAIL_TO")
if any(not os.environ.get(key) for key in required):
    sys.exit(0)

message = EmailMessage()
message["From"] = f"{os.environ.get('MAIL_FROM_NAME', 'Agent OS')} <{os.environ.get('MAIL_FROM', os.environ['MAIL_TO'])}>"
message["To"] = os.environ["MAIL_TO"]
message["Subject"] = f"[Agent OS] Fallo actualizando {stack} en {host}"
message.set_content(
    f"El actualizador de {stack} en {host} ha fallado.\n\n"
    f"Motivo: {reason}\n\n"
    "Revisa el journal del host:\n"
    "  journalctl -u agent-os-compose-update.service -n 100 --no-pager\n"
)

context = ssl.create_default_context()
with smtplib.SMTP(os.environ["BREVO_SMTP_HOST"], int(os.environ.get("BREVO_SMTP_PORT", "587")), timeout=20) as smtp:
    smtp.ehlo()
    smtp.starttls(context=context)
    smtp.ehlo()
    smtp.login(os.environ["BREVO_SMTP_USER"], os.environ["BREVO_SMTP_KEY"])
    smtp.send_message(message)
PY
    ) || log "warning: failure notification could not be sent"
}

rollback_stack() {
    local stack="$1" compose_dir="$2" compose_file="$3" service="$4" container="$5"
    local image_ref="$6" health_url="$7" timeout="$8" backup_dir="$9"
    local old_image_id="${10}" reason="${11}"

    log "ROLLBACK $stack: $reason"
    docker logs --tail 100 "$container" > "$backup_dir/container-failure.log" 2>&1 || true

    if ! ( cd "$compose_dir" && docker compose -f "$compose_file" stop "$service" ); then
        log "warning: could not stop $service before restoring data"
    fi

    if ! restore_volumes "$backup_dir"; then
        notify_failure "$stack" "$reason; rollback could not restore data"
        return 2
    fi

    if ! docker tag "$old_image_id" "$image_ref"; then
        notify_failure "$stack" "$reason; rollback could not retag old image"
        return 2
    fi

    if ( cd "$compose_dir" && docker compose -f "$compose_file" up -d --force-recreate "$service" ) \
        && wait_healthy "$container" "$health_url" "$timeout"; then
        log "rollback completed successfully for $stack"
        notify_failure "$stack" "$reason; rollback completed and service is healthy"
    else
        notify_failure "$stack" "$reason; ROLLBACK FAILED, manual intervention required"
        return 2
    fi
    return 2
}

update_stack() {
    local stack="$1" compose_dir="$2" compose_file="$3" service="$4" container="$5"
    local image_ref="$6" health_url="$7" timeout="$8"
    local old_image_id new_image_id timestamp backup_dir

    log "== $stack =="
    [[ -d "$compose_dir" ]] || {
        log "compose directory not found: $compose_dir"
        notify_failure "$stack" "compose directory not found"
        return 2
    }
    [[ -f "$compose_dir/$compose_file" ]] || {
        log "compose file not found: $compose_dir/$compose_file"
        notify_failure "$stack" "compose file not found"
        return 2
    }
    docker inspect "$container" >/dev/null 2>&1 || {
        log "container not found: $container"
        notify_failure "$stack" "container not found"
        return 2
    }

    old_image_id="$(docker inspect -f '{{.Image}}' "$container")"
    log "current image: $old_image_id"

    if ! ( cd "$compose_dir" && docker compose -f "$compose_file" pull "$service" ); then
        log "image pull failed for $stack"
        notify_failure "$stack" "image pull failed"
        return 2
    fi

    new_image_id="$(docker image inspect -f '{{.Id}}' "$image_ref" 2>/dev/null || true)"
    [[ -n "$new_image_id" ]] || {
        log "pulled image not found locally: $image_ref"
        notify_failure "$stack" "pulled image not found locally"
        return 2
    }

    if [[ "$new_image_id" == "$old_image_id" ]]; then
        log "no update available (digest unchanged)"
        return 0
    fi

    log "new image: $new_image_id"

    timestamp="$(date -u '+%Y%m%dT%H%M%SZ')"
    backup_dir="$(stack_backup_dir "$stack" "$timestamp")"

    # Stop the service first so the SQLite volumes are quiescent and the backup
    # is consistent. The old container is kept and can be started again if the
    # backup step itself fails.
    if ! ( cd "$compose_dir" && docker compose -f "$compose_file" stop "$service" ); then
        log "could not stop $service before backup; aborting update"
        notify_failure "$stack" "could not stop service before backup"
        return 2
    fi

    if ! backup_stack "$stack" "$compose_dir" "$container" "$image_ref" "$old_image_id" "$timestamp"; then
        log "backup failed, restarting previous container"
        docker start "$container" >/dev/null 2>&1 || true
        notify_failure "$stack" "backup failed, previous container restarted"
        return 2
    fi

    if ! ( cd "$compose_dir" && docker compose -f "$compose_file" up -d --force-recreate --remove-orphans "$service" ); then
        rollback_stack "$stack" "$compose_dir" "$compose_file" "$service" "$container" \
            "$image_ref" "$health_url" "$timeout" "$backup_dir" "$old_image_id" \
            "compose up failed"
        return 2
    fi

    if ! wait_healthy "$container" "$health_url" "$timeout"; then
        rollback_stack "$stack" "$compose_dir" "$compose_file" "$service" "$container" \
            "$image_ref" "$health_url" "$timeout" "$backup_dir" "$old_image_id" \
            "health check failed after update"
        return 2
    fi

    log "update healthy: $stack ($old_image_id -> $new_image_id)"
    prune_backups "$stack"
    printf '%s|%s|ok|%s|%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$stack" "$old_image_id" "$new_image_id" \
        >> "$STATE_DIR/history.log"
    return 0
}

main() {
    require_root
    [[ -f "$CONFIG_FILE" ]] || die "config not found: $CONFIG_FILE"
    mkdir -p "$BACKUP_ROOT" "$STATE_DIR"
    chmod 700 "$BACKUP_ROOT" "$STATE_DIR"

    exec 9>"$LOCK_FILE"
    flock -n 9 || {
        log "another update run is in progress; exiting"
        exit 0
    }

    local line stack compose_dir compose_file service container image_ref health_url timeout
    local failures=0

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}"
        line="$(trim "$line")"
        [[ -z "$line" ]] && continue

        IFS='|' read -r stack compose_dir compose_file service container image_ref health_url timeout <<< "$line"
        stack="$(trim "${stack:-}")"
        compose_dir="$(trim "${compose_dir:-}")"
        compose_file="$(trim "${compose_file:-}")"
        service="$(trim "${service:-}")"
        container="$(trim "${container:-}")"
        image_ref="$(trim "${image_ref:-}")"
        health_url="$(trim "${health_url:-}")"
        timeout="$(trim "${timeout:-180}")"

        if [[ -z "$stack" || -z "$compose_dir" || -z "$compose_file" || -z "$service" \
            || -z "$container" || -z "$image_ref" ]]; then
            log "invalid config line: $line"
            failures=$((failures + 1))
            continue
        fi

        if ! update_stack "$stack" "$compose_dir" "$compose_file" "$service" "$container" \
            "$image_ref" "$health_url" "$timeout"; then
            failures=$((failures + 1))
        fi
    done < "$CONFIG_FILE"

    if (( failures > 0 )); then
        log "finished with $failures failed stack(s)"
        exit 2
    fi
    log "all stacks up to date"
}

main "$@"
