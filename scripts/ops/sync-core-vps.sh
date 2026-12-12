#!/usr/bin/env bash
# ==============================================================================
# sync-core-vps.sh — Sincroniza Agent OS Core en el VPS de Hermes
#
# Disparo post-merge/push desde el workstation del operador:
#   1. Despliega templates/hermes/sync_agent_os_core.sh en
#      ~/.hermes/scripts/ del VPS (fichero físico + symlink en ~/scripts/,
#      regla del runbook: el cron no_agent exige ruta resuelta dentro de
#      ~/.hermes/scripts/).
#   2. Copia .agents/config/fleet.yaml (gitignored: nunca viaja por git) con
#      rsync y lo deja con permisos 600. Nunca imprime su contenido.
#   3. Ejecuta el sincronizador en el VPS con la rama destino parametrizada
#      (defecto main). Si hay novedades, Hermes emite el reporte para WhatsApp.
#   4. Con --verify comprueba rama/commit/VERSION/skills y sha256 del fleet.
#
# Uso:
#   scripts/ops/sync-core-vps.sh [--dry-run] [--verify] [--skip-fleet]
#                                [--branch main] [--target ALIAS_SSH]
#     --dry-run     Muestra los comandos sin ejecutar ssh/rsync (sin red)
#     --verify      Verificación extra tras sincronizar (rama, commit, sha256)
#     --skip-fleet  No copiar fleet.yaml (solo plantilla + sync)
#     --branch B    Rama destino (defecto: main; env: AGENT_OS_SYNC_BRANCH)
#     --target T    Destino ssh (defecto: alias del nodo Hermes; env: SYNC_CORE_SSH_TARGET)
#
# Referencia de patrón: sync-blog-pipeline-vps.sh (repo romensuarez-web).
# Coste de inferencia: $0 tokens.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
FLEET_LOCAL="${REPO_ROOT}/.agents/config/fleet.yaml"
TEMPLATE_LOCAL="${REPO_ROOT}/templates/hermes/sync_agent_os_core.sh"
REMOTE_REPO_REL="projects/agent-os"
REMOTE_SCRIPTS_REL=".hermes/scripts"

SSH_TARGET="${SYNC_CORE_SSH_TARGET:-datamanager}"
SYNC_BRANCH="${AGENT_OS_SYNC_BRANCH:-main}"
DRY_RUN=false
VERIFY=false
SKIP_FLEET=false

usage() {
    echo "Uso: scripts/ops/sync-core-vps.sh [--dry-run] [--verify] [--skip-fleet] [--branch main] [--target ALIAS_SSH]"
}

parse_args() {
    while [ "$#" -gt 0 ]; do
        case "$1" in
            -n|--dry-run) DRY_RUN=true ;;
            --verify) VERIFY=true ;;
            --skip-fleet) SKIP_FLEET=true ;;
            --branch)
                [ "$#" -ge 2 ] || { echo "❌ --branch requiere valor" >&2; return 2; }
                SYNC_BRANCH="$2"; shift ;;
            --target)
                [ "$#" -ge 2 ] || { echo "❌ --target requiere valor" >&2; return 2; }
                SSH_TARGET="$2"; shift ;;
            -h|--help) usage; return 0 ;;
            --*) echo "❌ Opción desconocida: $1" >&2; usage >&2; return 2 ;;
            *) SSH_TARGET="$1" ;;
        esac
        shift
    done
}

print_cmd() {
    # Visualización del comando en dry-run (la ejecución real usa arrays).
    printf '+ %s\n' "$*"
}

# run_rsync / run_ssh: en dry-run solo imprimen; nunca tocan la red.
run_rsync() {
    if [ "${DRY_RUN}" = true ]; then
        echo "🔍 Dry-run (sin ejecutar):"
        print_cmd rsync "$@"
    else
        rsync "$@"
    fi
}

run_ssh() {
    local target="$1"; shift
    if [ "${DRY_RUN}" = true ]; then
        echo "🔍 Dry-run (sin ejecutar):"
        print_cmd ssh "${target}" "$@"
    else
        ssh "${target}" "$@"
    fi
}

sync_core_vps() {
    if [ ! -f "${TEMPLATE_LOCAL}" ]; then
        echo "❌ ERROR: no existe la plantilla ${TEMPLATE_LOCAL}" >&2
        return 1
    fi

    if git -C "${REPO_ROOT}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        local local_branch
        local_branch="$(git -C "${REPO_ROOT}" rev-parse --abbrev-ref HEAD)"
        if [ "${local_branch}" != "${SYNC_BRANCH}" ]; then
            echo "⚠️  Checkout local en rama '${local_branch}', no en '${SYNC_BRANCH}'. Se sincroniza tal cual está en disco."
        fi
        if [ -n "$(git -C "${REPO_ROOT}" status --porcelain --untracked-files=no)" ]; then
            echo "⚠️  Hay cambios sin commitear en el repo local; el sync del VPS recogerá el commit, no el working tree."
        fi
    fi

    echo "🚀 Sincronizando Agent OS Core → ${SSH_TARGET} (rama ${SYNC_BRANCH})"

    # 1. Plantilla del sincronizador (fichero físico en ~/.hermes/scripts/).
    run_rsync -az "${TEMPLATE_LOCAL}" \
        "${SSH_TARGET}:~/${REMOTE_SCRIPTS_REL}/sync_agent_os_core.sh"
    run_ssh "${SSH_TARGET}" \
        "chmod +x ~/${REMOTE_SCRIPTS_REL}/sync_agent_os_core.sh && mkdir -p ~/scripts && ln -sfn ~/${REMOTE_SCRIPTS_REL}/sync_agent_os_core.sh ~/scripts/sync_agent_os_core.sh"

    # 2. fleet.yaml (gitignored): viaja solo por rsync, permisos 600, sin imprimirlo.
    if [ "${SKIP_FLEET}" = true ]; then
        echo "⏭️  --skip-fleet: no se copia fleet.yaml"
    elif [ -f "${FLEET_LOCAL}" ]; then
        run_rsync -az "${FLEET_LOCAL}" \
            "${SSH_TARGET}:~/${REMOTE_REPO_REL}/.agents/config/fleet.yaml"
        run_ssh "${SSH_TARGET}" \
            "chmod 600 ~/${REMOTE_REPO_REL}/.agents/config/fleet.yaml"
    else
        echo "⚠️  Sin fleet.yaml local (${FLEET_LOCAL}); se omite. Las skills seguirán sin resolver la flota en el VPS."
    fi

    # 3. Sincronización en el VPS (pull ff-only + symlinks de skills + status).
    run_ssh "${SSH_TARGET}" \
        "AGENT_OS_SYNC_BRANCH='${SYNC_BRANCH}' bash ~/${REMOTE_SCRIPTS_REL}/sync_agent_os_core.sh --verbose"

    # 4. Verificación opcional.
    if [ "${VERIFY}" = true ]; then
        echo "🔍 Verificación en ${SSH_TARGET}:"
        run_ssh "${SSH_TARGET}" \
            "cd ~/${REMOTE_REPO_REL} && echo rama=\$(git branch --show-current) && git log -1 --format='HEAD %h %ci %s' && echo VERSION=\$(cat VERSION) && ls .agents/skills | wc -l && stat -c 'fleet.yaml %a %s bytes' .agents/config/fleet.yaml 2>/dev/null || echo 'fleet.yaml AUSENTE'"
        if [ -f "${FLEET_LOCAL}" ] && [ "${SKIP_FLEET}" = false ]; then
            echo "sha256 local fleet.yaml: $(sha256sum "${FLEET_LOCAL}" | awk '{print $1}')"
            run_ssh "${SSH_TARGET}" \
                "sha256sum ~/${REMOTE_REPO_REL}/.agents/config/fleet.yaml"
        fi
    fi

    if [ "${DRY_RUN}" = true ]; then
        echo "✅ Dry-run completado: no se ha ejecutado ssh/rsync."
    else
        echo "✅ Sync-core-vps completado en ${SSH_TARGET} (rama ${SYNC_BRANCH})."
        echo "💡 Si hubo novedades, Hermes envía el reporte por WhatsApp; recarga con /reload-skills."
    fi
}

# Solo ejecuta como programa; al hacer `source` (tests) expone las funciones.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    parse_args "$@"
    sync_core_vps
fi
