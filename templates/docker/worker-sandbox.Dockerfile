# ==============================================================================
# templates/docker/worker-sandbox.Dockerfile — Plantilla de Contenedor No-Root
# ==============================================================================
# Contenedor aislado para ejecución de tareas y workers de Agent OS.
# Conforme estrictamente con .agents/rules/global/agent-sandbox.md:
#   - Usuario sin privilegios no-root (UID 10001, GID 10001).
#   - Sin herramientas de escalada (sin sudo ni suid binarios).
#   - Directorio de trabajo /workspace con permisos acotados.
# ==============================================================================

FROM alpine:3.20

# Instalar utilidades esenciales para scripts del core
RUN apk update && \
    apk add --no-cache \
        bash \
        coreutils \
        git \
        python3 \
        jq \
        curl \
        ca-certificates && \
    rm -rf /var/cache/apk/*

# Crear usuario y grupo no privilegiado (UID 10001)
RUN addgroup -g 10001 worker && \
    adduser -u 10001 -G worker -h /workspace -s /bin/bash -D worker

# Crear directorio /workspace con permisos para el usuario worker
RUN mkdir -p /workspace && \
    chown -R 10001:10001 /workspace

# Establecer usuario no-root por defecto
USER 10001:10001
WORKDIR /workspace

ENV HOME=/workspace
ENV USER=worker
ENV PATH="/workspace/.local/bin:$PATH"

# Entrada interactiva determinista
ENTRYPOINT ["/bin/bash"]
