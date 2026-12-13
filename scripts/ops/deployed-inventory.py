#!/usr/bin/env python3
"""Sonda read-only de servicios desplegados en la flota (VPS + Coolify).

Objetivo: responder "¿qué tengo desplegado y qué no se actualiza solo?" sin
tocar nada. Lee el registro declarativo, inventaría los contenedores por SSH,
cruza cada entrada con su contenedor y compara el estado real contra el upstream.

Fuentes:
- Registro: .agents/config/tooling-registry.yaml (update_class, registry.image,
  host_role, stateful, secret_bearing, self_updates, adapter).
- Topología: .agents/config/fleet.yaml (nodes[].role y alias SSH).
- Hosts: `docker ps` + `docker inspect` + `docker image inspect` por SSH, solo
  lectura, BatchMode y timeout corto. Nunca ejecuta pull/up/apply.
- Upstream: GitHub releases, PyPI, Docker Hub tags y GHCR tags/digest. Sin
  credenciales obligatorias; usa GITHUB_TOKEN/GH_TOKEN si existe, sin imprimirlo.

Reglas de decisión:
- Tag fijado (X.Y.Z): compara versión actual vs última versión estable upstream.
- Tag flotante (latest/main/hosted/6-alpine): compara digest local vs remoto;
  si no hay digest, cae a versión OCI/label y avisa de que no puede confirmar.
- `self_updates: true` (Coolify): se muestra como auto-gestionado y no cuenta
  como actualización manual.
- Imagen construida en local (ID opaco, sin repo upstream): `built_locally`.
- Sin match o sin upstream: `unverified`/`not_found`, nunca un falso "al día".

Uso:
  deployed-inventory.py                 # sonda live (SSH + upstream), tabla
  deployed-inventory.py --json          # mismo informe en JSON
  deployed-inventory.py --check         # exit 1 si hay actualizaciones confirmadas
  deployed-inventory.py --declared      # offline: solo registro declarado
  deployed-inventory.py --no-network    # SSH sí, upstream no
  deployed-inventory.py --tool glances --json
  deployed-inventory.py --strict        # exit 2 si hay entradas sin verificar

Exit codes: 0 sin actualizaciones | 1 actualizaciones confirmadas | 2 error fatal
o, con --strict, entradas sin verificar.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable

try:
    import yaml
except ImportError:  # pragma: no cover - se valida en main()
    yaml = None

SCHEMA_VERSION = 1
USER_AGENT = "agent-os-deployed-inventory/1"
HTTP_TIMEOUT = float(os.environ.get("DEPLOYED_INVENTORY_HTTP_TIMEOUT", "8"))
SSH_TIMEOUT = float(os.environ.get("DEPLOYED_INVENTORY_SSH_TIMEOUT", "15"))
MAX_WORKERS = int(os.environ.get("DEPLOYED_INVENTORY_WORKERS", "6"))

# ------------------------------------------------------------------------------
# Modelo de datos
# ------------------------------------------------------------------------------


@dataclass(frozen=True)
class ParsedVersion:
    parts: tuple[int, ...]
    precision: int
    kind: str  # "semver" | "date"

    def normalized(self) -> str:
        return ".".join(str(p) for p in self.parts)


@dataclass
class Container:
    host: str
    name: str
    image: str
    image_id: str = ""
    repo_digests: list[str] = field(default_factory=list)
    image_labels: dict[str, str] = field(default_factory=dict)
    labels: dict[str, str] = field(default_factory=dict)
    state: str = ""

    @property
    def digest(self) -> str | None:
        for item in self.repo_digests:
            if "@sha256:" in item:
                return "sha256:" + item.split("@sha256:", 1)[1]
        return None

    @property
    def oci_version(self) -> str:
        for source in (self.image_labels, self.labels):
            value = source.get("org.opencontainers.image.version")
            if value:
                return str(value).strip()
        return ""

    @property
    def resource_name(self) -> str:
        for key in ("coolify.resourceName", "coolify.serviceName"):
            value = self.labels.get(key)
            if value:
                return str(value)
        return ""

    @property
    def project_name(self) -> str:
        value = self.labels.get("coolify.projectName")
        return str(value) if value else ""


@dataclass
class Upstream:
    version: str | None = None
    version_pv: ParsedVersion | None = None
    source: str = "none"
    status: str = "unverified"  # ok | unverified | rate_limited | unreachable | not_found
    detail: str = ""
    digest: str | None = None


@dataclass
class HostProbe:
    node: str
    role: str
    alias: str
    reachable: bool = False
    error: str = ""
    containers: list[Container] = field(default_factory=list)


@dataclass
class EntryReport:
    tool: str
    display_name: str
    update_class: str
    host_role: str
    host: str | None = None
    container: str | None = None
    containers: list[str] = field(default_factory=list)
    image: str | None = None
    image_repo: str | None = None
    tag: str | None = None
    pin: str = "unknown"
    current_version: str | None = None
    current_version_source: str = "unknown"
    current_digest: str | None = None
    upstream_version: str | None = None
    upstream_digest: str | None = None
    upstream_source: str = "none"
    upstream_status: str = "unverified"
    update_available: bool | None = None
    status: str = "unverified"
    action: str = "verify"
    reason: str = ""
    match: str = "none"
    stateful: bool = False
    secret_bearing: bool = False
    self_updates: bool = False
    adapter: str = "manual"

    def as_dict(self) -> dict[str, Any]:
        return {
            "tool": self.tool,
            "display_name": self.display_name,
            "update_class": self.update_class,
            "host_role": self.host_role,
            "host": self.host,
            "container": self.container,
            "containers": self.containers,
            "image": self.image,
            "image_repo": self.image_repo,
            "tag": self.tag,
            "pin": self.pin,
            "current_version": self.current_version,
            "current_version_source": self.current_version_source,
            "current_digest": self.current_digest,
            "upstream_version": self.upstream_version,
            "upstream_digest": self.upstream_digest,
            "upstream_source": self.upstream_source,
            "upstream_status": self.upstream_status,
            "update_available": self.update_available,
            "status": self.status,
            "action": self.action,
            "reason": self.reason,
            "match": self.match,
            "stateful": self.stateful,
            "secret_bearing": self.secret_bearing,
            "self_updates": self.self_updates,
            "adapter": self.adapter,
        }


# ------------------------------------------------------------------------------
# Configuración y utilidades
# ------------------------------------------------------------------------------


def repo_root() -> Path:
    env = os.environ.get("TOOLING_ROOT_DIR")
    if env:
        return Path(env).expanduser().resolve()
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=5,
            check=False,
        )
        if out.returncode == 0 and out.stdout.strip():
            return Path(out.stdout.strip()).resolve()
    except Exception:
        pass
    return Path(__file__).resolve().parents[2]


def load_yaml(path: Path) -> dict[str, Any]:
    if yaml is None:
        raise RuntimeError("PyYAML no está disponible; instálalo para leer el registro.")
    if not path.is_file():
        raise FileNotFoundError(str(path))
    with path.open("r", encoding="utf-8") as fh:
        data = yaml.safe_load(fh) or {}
    if not isinstance(data, dict):
        raise ValueError(f"{path} no contiene un objeto YAML")
    return data


def load_registry(root: Path) -> dict[str, Any]:
    return load_yaml(root / ".agents" / "config" / "tooling-registry.yaml")


def load_fleet(root: Path) -> dict[str, Any]:
    path = root / ".agents" / "config" / "fleet.yaml"
    if not path.is_file():
        return {}
    try:
        return load_yaml(path)
    except Exception:
        return {}


def now_utc() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def normalize_token(value: str) -> str:
    return re.sub(r"[^a-z0-9]", "", (value or "").lower())


# ------------------------------------------------------------------------------
# Versiones y tags
# ------------------------------------------------------------------------------

_SEMVER_RE = re.compile(r"^v?(\d+(?:\.\d+){0,3})(?:[-+_].*)?$")
_DATE_RE = re.compile(r"^(\d{4})[.\-](\d{1,2})[.\-](\d{1,2})(?:[T\-_.].*)?$")
_RELEASE_DATE_RE = re.compile(r"^RELEASE\.(\d{4})-(\d{2})-(\d{2}).*$")

FLOATING_TAGS = {
    "latest", "main", "master", "next", "nightly", "edge", "dev", "stable",
    "hosted", "rolling", "production", "release", "head", "current",
}
_PRE_RELEASE_RE = re.compile(
    r"(?:^|[-_.])(rc|alpha|beta|pre|preview|nightly|next|dev|edge|test|canary|snapshot)(?:[-_.\d]|$)",
    re.IGNORECASE,
)


def parse_version(raw: str | None) -> ParsedVersion | None:
    if not raw:
        return None
    text = str(raw).strip()
    if not text:
        return None
    match = _RELEASE_DATE_RE.match(text)
    if match:
        return ParsedVersion(
            (int(match.group(1)), int(match.group(2)), int(match.group(3))), 3, "date"
        )
    match = _DATE_RE.match(text)
    if match:
        return ParsedVersion(
            (int(match.group(1)), int(match.group(2)), int(match.group(3))), 3, "date"
        )
    match = _SEMVER_RE.match(text)
    if not match:
        return None
    parts = tuple(int(piece) for piece in match.group(1).split("."))
    return ParsedVersion(parts, len(parts), "semver")


def compare_versions(left: ParsedVersion, right: ParsedVersion) -> int | None:
    if left.kind != right.kind:
        return None
    size = max(len(left.parts), len(right.parts))
    a = left.parts + (0,) * (size - len(left.parts))
    b = right.parts + (0,) * (size - len(right.parts))
    return (a > b) - (a < b)


def classify_tag(tag: str | None) -> str:
    if not tag:
        return "none"
    lowered = tag.strip().lower()
    if lowered in FLOATING_TAGS or lowered.startswith("latest"):
        return "floating"
    if lowered.startswith(("sha-", "git-", "nightly-", "next-", "dev-")):
        return "floating"
    parsed = parse_version(tag)
    if parsed is None:
        return "unparsed"
    if parsed.kind == "date":
        return "date"
    if parsed.precision == 1:
        return "major"
    if parsed.precision == 2:
        return "minor"
    return "pinned"


def best_stable_version(tags: Iterable[str]) -> ParsedVersion | None:
    """Elige la versión estable más alta de una lista de tags.

    Descarta canales flotantes, builds por commit y pre-releases. Prefiere
    semver sobre fechas y, a igualdad de partes, la mayor precisión (6.83.0 >
    6.83 > 6). Ignora sufijos de sabor (alpine, slim, full...).
    """
    candidates: list[ParsedVersion] = []
    for tag in tags:
        lowered = str(tag).strip().lower()
        if not lowered or lowered in FLOATING_TAGS:
            continue
        if lowered.startswith(("sha-", "sha256-", "git-", "nightly", "next", "dev-", "edge-")):
            continue
        parsed = parse_version(lowered)
        if parsed is None:
            continue
        if parsed.kind == "semver" and _PRE_RELEASE_RE.search(lowered):
            continue
        candidates.append(parsed)
    if not candidates:
        return None
    semver = [c for c in candidates if c.kind == "semver"]
    pool = semver or [c for c in candidates if c.kind == "date"]
    if not pool:
        return None
    pool.sort(key=lambda item: (item.parts, item.precision), reverse=True)
    return pool[0]


# ------------------------------------------------------------------------------
# Imágenes y contenedores
# ------------------------------------------------------------------------------

_IMAGE_ID_RE = re.compile(r"^[0-9a-f]{12,64}$", re.IGNORECASE)


@dataclass(frozen=True)
class ImageRef:
    raw: str
    host: str
    repo: str
    tag: str | None
    digest: str | None
    is_id: bool = False

    @property
    def basename(self) -> str:
        return self.repo.split("/")[-1] if self.repo else ""


def parse_image_ref(raw: str | None) -> ImageRef:
    text = (raw or "").strip()
    if not text:
        return ImageRef("", "", "", None, None, True)
    if _IMAGE_ID_RE.match(text) or re.fullmatch(r"sha256:[0-9a-f]{64}", text, re.IGNORECASE):
        return ImageRef(text, "", "", None, None, True)

    digest = None
    if "@" in text:
        text, digest = text.split("@", 1)

    tag = None
    last_slash = text.rfind("/")
    last_colon = text.rfind(":")
    if last_colon > last_slash:
        text, tag = text[:last_colon], text[last_colon + 1 :]

    parts = text.split("/")
    host = "docker.io"
    if len(parts) > 1 and ("." in parts[0] or ":" in parts[0] or parts[0] == "localhost"):
        host = parts[0]
        parts = parts[1:]
    repo = "/".join(parts)
    if host in ("docker.io", "index.docker.io", "registry-1.docker.io") and repo.startswith("library/"):
        repo = repo[len("library/") :]
    return ImageRef(text, host, repo, tag, digest, False)


def dockerhub_repo(ref: ImageRef) -> str:
    repo = ref.repo
    if "/" not in repo:
        repo = f"library/{repo}"
    return repo


# ------------------------------------------------------------------------------
# HTTP fail-soft
# ------------------------------------------------------------------------------


def http_json(url: str, headers: dict[str, str] | None = None) -> tuple[int, Any, str]:
    request_headers = {"User-Agent": USER_AGENT, "Accept": "application/json"}
    if headers:
        request_headers.update(headers)
    request = urllib.request.Request(url, headers=request_headers)
    try:
        with urllib.request.urlopen(request, timeout=HTTP_TIMEOUT) as response:
            payload = response.read().decode("utf-8", "replace")
            return response.status, json.loads(payload), ""
    except urllib.error.HTTPError as exc:
        if exc.code in (403, 429):
            return exc.code, None, "rate_limited"
        return exc.code, None, f"http_{exc.code}"
    except Exception as exc:  # URLError, timeout, JSON inválido...
        return 0, None, type(exc).__name__


def github_auth_headers() -> dict[str, str]:
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    return {"Authorization": f"Bearer {token}"} if token else {}


def github_latest(owner_repo: str) -> Upstream:
    owner_repo = owner_repo.strip("/")
    if not owner_repo or "/" not in owner_repo:
        return Upstream(source="github", status="not_found", detail="repo inválido")
    status, data, error = http_json(
        f"https://api.github.com/repos/{owner_repo}/releases/latest",
        github_auth_headers(),
    )
    if status == 200 and isinstance(data, dict) and data.get("tag_name"):
        tag = str(data["tag_name"])
        parsed = parse_version(tag)
        return Upstream(
            version=parsed.normalized() if parsed else tag.lstrip("v"),
            version_pv=parsed,
            source="github-release",
            status="ok",
        )
    if error == "rate_limited":
        return Upstream(source="github", status="rate_limited", detail="github 403/429")
    # Fallback: tags del repo (sin releases formales)
    status, data, error = http_json(
        f"https://api.github.com/repos/{owner_repo}/tags?per_page=100",
        github_auth_headers(),
    )
    if status == 200 and isinstance(data, list):
        parsed = best_stable_version(
            str(item.get("name", "")) for item in data if isinstance(item, dict)
        )
        if parsed:
            return Upstream(
                version=parsed.normalized(),
                version_pv=parsed,
                source="github-tags",
                status="ok",
            )
    return Upstream(source="github", status="unverified", detail=error or "sin release/tags")


def pypi_latest(package: str) -> Upstream:
    if not package:
        return Upstream(source="pypi", status="not_found", detail="paquete vacío")
    status, data, error = http_json(f"https://pypi.org/pypi/{urllib.parse.quote(package)}/json")
    if status == 200 and isinstance(data, dict):
        version = str((data.get("info") or {}).get("version") or "")
        parsed = parse_version(version)
        if parsed:
            return Upstream(
                version=parsed.normalized(),
                version_pv=parsed,
                source="pypi",
                status="ok",
            )
    return Upstream(source="pypi", status="unverified", detail=error or "sin versión")


def dockerhub_tags(repo: str, max_pages: int = 3) -> list[str]:
    tags: list[str] = []
    for page in range(1, max_pages + 1):
        url = (
            "https://hub.docker.com/v2/repositories/"
            f"{urllib.parse.quote(repo, safe='/')}/tags?page_size=100&ordering=last_updated&page={page}"
        )
        status, data, _ = http_json(url)
        if status != 200 or not isinstance(data, dict):
            break
        results = data.get("results") or []
        tags.extend(str(item.get("name", "")) for item in results if isinstance(item, dict))
        if not data.get("next"):
            break
    return tags


def dockerhub_latest(repo: str) -> Upstream:
    tags = dockerhub_tags(repo)
    parsed = best_stable_version(tags)
    if parsed:
        return Upstream(
            version=parsed.normalized(),
            version_pv=parsed,
            source="dockerhub-tags",
            status="ok",
        )
    if tags:
        return Upstream(source="dockerhub-tags", status="unverified", detail="sin tag estable")
    return Upstream(source="dockerhub-tags", status="unreachable", detail="sin tags")


def dockerhub_digest(repo: str, tag: str) -> str | None:
    url = (
        "https://hub.docker.com/v2/repositories/"
        f"{urllib.parse.quote(repo, safe='/')}/tags/{urllib.parse.quote(tag, safe='')}"
    )
    status, data, _ = http_json(url)
    if status == 200 and isinstance(data, dict):
        digest = data.get("digest")
        if isinstance(digest, str) and digest.startswith("sha256:"):
            return digest
    return None


def ghcr_token(repo: str) -> str | None:
    status, data, _ = http_json(
        f"https://ghcr.io/token?scope=repository:{urllib.parse.quote(repo, safe='/')}:pull&service=ghcr.io"
    )
    if status == 200 and isinstance(data, dict) and data.get("token"):
        return str(data["token"])
    return None


def ghcr_digest(repo: str, tag: str) -> str | None:
    token = ghcr_token(repo)
    if not token:
        return None
    url = f"https://ghcr.io/v2/{repo}/manifests/{urllib.parse.quote(tag, safe='')}"
    request = urllib.request.Request(
        url,
        method="HEAD",
        headers={
            "User-Agent": USER_AGENT,
            "Authorization": f"Bearer {token}",
            "Accept": (
                "application/vnd.oci.image.index.v1+json, "
                "application/vnd.docker.distribution.manifest.list.v2+json, "
                "application/vnd.docker.distribution.manifest.v2+json"
            ),
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=HTTP_TIMEOUT) as response:
            digest = response.headers.get("Docker-Content-Digest")
            return digest if digest and digest.startswith("sha256:") else None
    except Exception:
        return None


def ghcr_tags(repo: str) -> list[str]:
    token = ghcr_token(repo)
    if not token:
        return []
    status, data, _ = http_json(
        f"https://ghcr.io/v2/{repo}/tags/list?n=1000",
        {"Authorization": f"Bearer {token}"},
    )
    if status == 200 and isinstance(data, dict):
        return [str(tag) for tag in (data.get("tags") or [])]
    return []


def ghcr_latest(repo: str) -> Upstream:
    parsed = best_stable_version(ghcr_tags(repo))
    if parsed:
        return Upstream(
            version=parsed.normalized(),
            version_pv=parsed,
            source="ghcr-tags",
            status="ok",
        )
    return Upstream(source="ghcr-tags", status="unverified", detail="sin tag estable")


def registry_digest(ref: ImageRef) -> str | None:
    if not ref.repo or not ref.tag:
        return None
    if ref.host == "ghcr.io":
        return ghcr_digest(ref.repo, ref.tag)
    if ref.host in ("docker.io", "index.docker.io", "registry-1.docker.io"):
        return dockerhub_digest(dockerhub_repo(ref), ref.tag)
    return None


def resolve_upstream(entry: dict[str, Any], actual: ImageRef | None) -> Upstream:
    registry = entry.get("registry") or {}
    reg_type = str(registry.get("type") or "").lower()
    declared = parse_image_ref(registry.get("image") or "")
    version_source = "none"

    if reg_type == "github":
        repo = ""
        match = re.search(r"api\.github\.com/repos/([^/]+/[^/]+)", str(registry.get("url") or ""))
        if match:
            repo = match.group(1)
        elif registry.get("repo"):
            repo = str(registry["repo"])
        upstream = github_latest(repo)
        version_source = "github-release"
    elif reg_type == "pypi":
        upstream = pypi_latest(str(registry.get("package") or ""))
        version_source = "pypi"
    elif actual and actual.host == "ghcr.io" and actual.repo:
        upstream = github_latest(actual.repo)
        version_source = "github-release"
        if upstream.status != "ok":
            upstream = ghcr_latest(actual.repo)
            version_source = "ghcr-tags"
    elif actual and actual.host in ("docker.io", "index.docker.io", "registry-1.docker.io") and actual.repo:
        upstream = dockerhub_latest(dockerhub_repo(actual))
        version_source = "dockerhub-tags"
        if upstream.status != "ok" and declared.repo and declared.repo != actual.repo:
            fallback = dockerhub_latest(dockerhub_repo(declared))
            if fallback.status == "ok":
                upstream = fallback
    elif declared.repo and declared.host in ("docker.io", "index.docker.io", "registry-1.docker.io"):
        upstream = dockerhub_latest(dockerhub_repo(declared))
        version_source = "dockerhub-tags"
    elif declared.repo and declared.host == "ghcr.io":
        upstream = github_latest(declared.repo)
        version_source = "github-release"
    else:
        upstream = Upstream(source="none", status="unverified", detail="sin fuente upstream")

    digest_ref = actual if actual and actual.tag and not actual.is_id else declared
    upstream.digest = registry_digest(digest_ref) if digest_ref else None
    if upstream.source == "none" and version_source != "none":
        upstream.source = version_source
    return upstream


# ------------------------------------------------------------------------------
# Inventario SSH
# ------------------------------------------------------------------------------

_SSH_LIST = "docker ps -aq | xargs -r docker inspect"


def ssh_run(alias: str, remote_command: str, timeout: float = SSH_TIMEOUT) -> tuple[int, str, str]:
    # BatchMode=yes rechaza hosts desconocidos sin prompt interactivo (fallback no-interactivo).
    # StrictHostKeyChecking=yes evita añadir claves automáticamente; requiere known_hosts previo.
    command = [
        "ssh",
        "-o", "BatchMode=yes",
        "-o", "StrictHostKeyChecking=yes",
        "-o", f"ConnectTimeout={max(2, int(timeout))}",
        alias,
        remote_command,
    ]
    try:
        result = subprocess.run(
            command,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=timeout,
            check=False,
        )
        return result.returncode, result.stdout, result.stderr
    except subprocess.TimeoutExpired:
        return 124, "", "timeout"
    except FileNotFoundError:
        return 127, "", "ssh no disponible"
    except Exception as exc:
        return 1, "", type(exc).__name__


def parse_json_array(payload: str) -> list[dict[str, Any]]:
    text = (payload or "").strip()
    if not text:
        return []
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return []
    return [item for item in data if isinstance(item, dict)] if isinstance(data, list) else []


def parse_json_lines(payload: str) -> list[dict[str, Any]]:
    """Parsea una salida JSONL; cada línea es un objeto independiente."""
    items: list[dict[str, Any]] = []
    for line in (payload or "").splitlines():
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            item = json.loads(line)
        except json.JSONDecodeError:
            continue
        if isinstance(item, dict):
            items.append(item)
    return items


def probe_host(node_id: str, node_cfg: dict[str, Any]) -> HostProbe:
    role = str(node_cfg.get("role") or node_cfg.get("host_role") or "")
    alias = str(node_cfg.get("alias") or node_id)
    probe = HostProbe(node=node_id, role=role, alias=alias)

    rc, stdout, stderr = ssh_run(alias, _SSH_LIST)
    if rc != 0:
        probe.error = (stderr or f"ssh rc={rc}").strip().splitlines()[-1][:160]
        return probe
    containers_json = parse_json_array(stdout)
    if not containers_json:
        probe.reachable = True
        return probe

    image_ids = sorted(
        {
            str(item.get("Image") or "")
            for item in containers_json
            if str(item.get("Image") or "").startswith("sha256:")
        }
    )
    images_json: list[dict[str, Any]] = []
    if image_ids:
        # Inspección tolerante: un ID huérfano no debe invalidar el resto.
        remote = (
            "for id in "
            + " ".join(image_ids)
            + "; do docker image inspect --format '{{json .}}' \"$id\" 2>/dev/null || true; done"
        )
        rc, stdout, _ = ssh_run(alias, remote)
        if rc == 0:
            images_json = parse_json_lines(stdout)
    images_by_id = {str(item.get("Id") or ""): item for item in images_json}

    for item in containers_json:
        name = str(item.get("Name") or "").lstrip("/")
        if not name:
            continue
        config = item.get("Config") or {}
        state = item.get("State") or {}
        image_id = str(item.get("Image") or "")
        image_obj = images_by_id.get(image_id) or {}
        image_config = image_obj.get("Config") or {}
        probe.containers.append(
            Container(
                host=node_id,
                name=name,
                image=str(config.get("Image") or ""),
                image_id=image_id,
                repo_digests=[str(value) for value in (image_obj.get("RepoDigests") or [])],
                image_labels={
                    str(key): str(value)
                    for key, value in (image_config.get("Labels") or {}).items()
                    if value is not None
                },
                labels={
                    str(key): str(value)
                    for key, value in (config.get("Labels") or {}).items()
                    if value is not None
                },
                state=str(state.get("Status") or ""),
            )
        )
    probe.reachable = True
    return probe


def probe_hosts(fleet: dict[str, Any]) -> list[HostProbe]:
    nodes = fleet.get("nodes") or {}
    if not isinstance(nodes, dict):
        return []
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, max(1, len(nodes)))) as pool:
        futures = [
            pool.submit(probe_host, str(node_id), cfg or {})
            for node_id, cfg in nodes.items()
            if isinstance(cfg, dict)
        ]
        return [future.result() for future in futures]


# ------------------------------------------------------------------------------
# Match registro <-> contenedor
# ------------------------------------------------------------------------------


def inspect_target(entry: dict[str, Any]) -> str:
    source = entry.get("version_source") or {}
    command = str(source.get("command") or "").strip()
    if not command.startswith("docker inspect "):
        return ""
    match = re.search(r"docker inspect\s+([A-Za-z0-9_.-]+)", command)
    return match.group(1) if match else ""


def match_container(
    tool_id: str,
    entry: dict[str, Any],
    container: Container,
) -> tuple[int, str]:
    declared = parse_image_ref((entry.get("registry") or {}).get("image") or "")
    actual = parse_image_ref(container.image)
    score = 0
    method = ""

    if declared.repo and actual.repo and not actual.is_id:
        declared_repo = declared.repo.lower()
        actual_repo = actual.repo.lower()
        if declared_repo == actual_repo:
            score, method = 100, "image"
        elif declared.basename and declared.basename == actual.basename:
            score, method = 85, "image_basename"
        elif actual_repo.startswith(declared_repo + "-") or declared_repo.startswith(actual_repo + "-"):
            score, method = 70, "image_prefix"

    aliases = entry.get("container_aliases") or []
    if isinstance(aliases, str):
        aliases = [aliases]
    tokens = {
        normalize_token(tool_id),
        normalize_token(str(entry.get("display_name") or "")),
        normalize_token(inspect_target(entry)),
    }
    tokens.update(normalize_token(str(alias)) for alias in aliases)
    tokens.discard("")
    container_name = normalize_token(container.name)
    resource = normalize_token(container.resource_name)
    project = normalize_token(container.project_name)

    if any(token and token in container_name for token in tokens):
        if score < 65:
            score, method = 65, "container_name"
    if resource and any(token and token in resource for token in tokens):
        if score < 55:
            score, method = 55, "coolify_resource"
    if project and any(token and token in project for token in tokens):
        if score < 60:
            score, method = 60, "coolify_project"
    return score, method


def choose_container(
    tool_id: str,
    entry: dict[str, Any],
    containers: list[Container],
) -> tuple[Container | None, str, list[Container]]:
    scored: list[tuple[float, Container, str]] = []
    for container in containers:
        score, method = match_container(tool_id, entry, container)
        if score <= 0:
            continue
        priority = 0.0
        lowered = container.name.lower()
        if container.state == "running":
            priority += 10
        if any(token in lowered for token in ("server", "-app", "web", "-1")):
            priority += 5
        if any(token in lowered for token in ("worker", "-db", "redis", "postgres")):
            priority -= 10
        if container.oci_version:
            priority += 2
        scored.append((score + priority, container, method))
    if not scored:
        return None, "none", []
    scored.sort(key=lambda item: (-item[0], item[1].name))
    best = scored[0]
    return best[1], best[2], [item[1] for item in scored]


# ------------------------------------------------------------------------------
# Evaluación
# ------------------------------------------------------------------------------


def evaluate_entry(
    tool_id: str,
    entry: dict[str, Any],
    probes: list[HostProbe],
    no_network: bool,
) -> EntryReport:
    role = str(entry.get("host_role") or (entry.get("version_source") or {}).get("host_role") or "")
    report = EntryReport(
        tool=tool_id,
        display_name=str(entry.get("display_name") or tool_id),
        update_class=str(entry.get("update_class") or "unknown"),
        host_role=role,
        stateful=bool(entry.get("stateful")),
        secret_bearing=bool(entry.get("secret_bearing")),
        self_updates=bool(entry.get("self_updates")),
        adapter=str(entry.get("adapter") or "manual"),
    )

    candidates = [probe for probe in probes if not role or probe.role == role]
    if not candidates:
        report.status = "unassigned"
        report.reason = "host_role sin nodo en fleet.yaml"
        report.action = "verify"
        return report

    best: tuple[float, Container, str, HostProbe] | None = None
    for probe in candidates:
        if not probe.reachable:
            continue
        container, method, _ = choose_container(tool_id, entry, probe.containers)
        if container is None:
            continue
        priority = 1 if method.startswith("image") else 0
        if best is None or priority > best[0]:
            best = (priority, container, method, probe)

    if best is None:
        report.status = "not_found" if all(probe.reachable for probe in candidates) else "host_unreachable"
        report.reason = (
            "sin contenedor que coincida con registro"
            if report.status == "not_found"
            else "host inaccesible"
        )
        report.action = "verify"
        return report

    _, container, method, probe = best
    report.host = probe.node
    report.container = container.name
    report.match = method
    report.containers = [c.name for c in probe.containers if match_container(tool_id, entry, c)[0] > 0]
    report.image = container.image
    ref = parse_image_ref(container.image)
    report.image_repo = ref.repo or None
    report.tag = ref.tag
    report.current_digest = container.digest
    report.pin = classify_tag(ref.tag)

    tag_version = parse_version(ref.tag) if ref.tag else None
    oci_version = parse_version(container.oci_version) if container.oci_version else None

    if report.pin == "pinned" and tag_version:
        current = tag_version
        report.current_version_source = "tag"
    elif oci_version:
        current = oci_version
        report.current_version_source = "oci_label"
    elif tag_version:
        current = tag_version
        report.current_version_source = "tag"
    else:
        current = None
        report.current_version_source = "unknown"
    report.current_version = current.normalized() if current else None

    if container.state and container.state != "running":
        report.status = "stopped"
        report.reason = f"contenedor en estado {container.state}"
        report.action = "verify"
        return report

    if no_network:
        report.status = "declared_only"
        report.reason = "sonda upstream desactivada (--no-network)"
        report.action = "verify"
        return report

    upstream = resolve_upstream(entry, ref)
    report.upstream_status = upstream.status
    report.upstream_source = upstream.source
    report.upstream_version = upstream.version
    report.upstream_digest = upstream.digest

    # Un label OCI puede describir la base (p. ej. Ubuntu 24.04), no la app.
    if current and report.current_version_source == "oci_label" and upstream.version_pv:
        incompatible = current.kind != upstream.version_pv.kind
        implausible = current.parts[0] > upstream.version_pv.parts[0] + 1
        if incompatible or implausible:
            current = None
            report.current_version = None
            report.current_version_source = "oci_label_suspect"

    declared = parse_image_ref((entry.get("registry") or {}).get("image") or "")
    local_build = (
        (ref.is_id and not current)
        or (
            declared.repo
            and "/" in declared.repo
            and ref.repo
            and "/" not in ref.repo
            and ref.basename == declared.basename
        )
        or (
            upstream.status in ("unreachable", "not_found")
            and ref.repo
            and "/" not in ref.repo
            and ref.host in ("docker.io", "index.docker.io", "registry-1.docker.io")
            and not current
        )
    )
    if local_build:
        report.status = "built_locally"
        report.reason = "imagen construida en local; sin repo upstream comparable"
        report.action = "none"
        return report

    if report.self_updates:
        report.status = "self_managed"
        report.reason = "autoactualización gestionada por el propio servicio"
        report.action = "none"
        if current and upstream.version_pv:
            comparison = compare_versions(current, upstream.version_pv)
            report.update_available = None if comparison is None else comparison < 0
        return report

    # Comparación por digest para tags flotantes/major/minor/date.
    digest_comparable = bool(report.current_digest and upstream.digest)
    digest_drift = (
        report.current_digest != upstream.digest if digest_comparable else None
    )

    if report.pin == "pinned" and current and upstream.version_pv:
        comparison = compare_versions(current, upstream.version_pv)
        if comparison is None:
            report.status = "unverified"
            report.reason = "tipos de versión incompatibles"
        elif comparison < 0:
            report.status = "update_available"
            report.reason = f"tag fijado: {report.current_version} -> {report.upstream_version}"
            report.update_available = True
            report.action = "update"
        elif comparison == 0:
            report.status = "up_to_date"
            report.reason = "tag fijado al día"
            report.update_available = False
            report.action = "none"
        else:
            report.status = "ahead"
            report.reason = "versión local por delante del upstream estable"
            report.update_available = False
            report.action = "none"
        return report

    if digest_comparable:
        if digest_drift:
            report.status = "update_available"
            report.reason = "digest remoto distinto (pull cambiaría la imagen)"
            report.update_available = True
            report.action = "update"
        else:
            report.status = "up_to_date"
            report.reason = "digest local == remoto"
            report.update_available = False
            report.action = "none"
        return report

    if current and upstream.version_pv:
        comparison = compare_versions(current, upstream.version_pv)
        if comparison is None:
            report.status = "unverified"
            report.reason = "tipos de versión incompatibles"
        elif report.pin == "major":
            current_major = current.parts[0]
            upstream_major = upstream.version_pv.parts[0]
            if upstream_major > current_major:
                report.status = "update_available"
                report.reason = f"nuevo major: {current_major} -> {upstream_major}"
                report.update_available = True
                report.action = "update"
            else:
                report.status = "major_pinned"
                report.reason = "pin por major; sin digest para confirmar minor/patch"
                report.update_available = False
                report.action = "pin"
        elif comparison < 0:
            report.status = "update_available"
            report.reason = f"{report.current_version} -> {report.upstream_version}"
            report.update_available = True
            report.action = "update"
        elif comparison == 0:
            report.status = "up_to_date"
            report.reason = "versión OCI al día"
            report.update_available = False
            report.action = "none"
        else:
            report.status = "ahead"
            report.reason = "versión local por delante"
            report.update_available = False
            report.action = "none"
        return report

    if ref.is_id or report.pin == "unparsed":
        report.status = "built_locally"
        report.reason = "imagen construida en local; sin repo upstream comparable"
        report.action = "none"
        return report

    report.status = "unverified"
    report.reason = f"sin comparación fiable (upstream: {upstream.status})"
    report.action = "verify"
    return report


def declared_tag(*values: object) -> str | None:
    """Devuelve el tag declarado a partir de `repo:tag`, `tag` o `vX.Y.Z`."""
    for value in values:
        text = str(value or "").strip()
        if not text:
            continue
        ref = parse_image_ref(text)
        return ref.tag if ref.tag else text
    return None


def declared_version(raw: str) -> str | None:
    """Normaliza un tag declarado (`v1.2.3`, `latest`, `repo:tag`) a versión legible."""
    text = str(raw or "").strip()
    if not text:
        return None
    ref = parse_image_ref(text)
    candidate = ref.tag if ref.tag else text
    parsed = parse_version(candidate)
    return parsed.normalized() if parsed else candidate


def declared_entry_report(
    tool_id: str,
    entry: dict[str, Any],
    fleet: dict[str, Any],
) -> EntryReport:
    role = str(entry.get("host_role") or (entry.get("version_source") or {}).get("host_role") or "")
    host = next(
        (
            str(node_id)
            for node_id, node_cfg in (fleet.get("nodes") or {}).items()
            if isinstance(node_cfg, dict) and str(node_cfg.get("role") or "") == role
        ),
        None,
    )
    declared = parse_image_ref((entry.get("registry") or {}).get("image") or "")
    report = EntryReport(
        tool=tool_id,
        display_name=str(entry.get("display_name") or tool_id),
        update_class=str(entry.get("update_class") or "unknown"),
        host_role=role,
        host=host,
        stateful=bool(entry.get("stateful")),
        secret_bearing=bool(entry.get("secret_bearing")),
        self_updates=bool(entry.get("self_updates")),
        adapter=str(entry.get("adapter") or "manual"),
        status="declared_only",
        reason="modo declarado (sin SSH ni red)",
        action="verify",
        pin=classify_tag(
            declared_tag(entry.get("target_policy"), entry.get("current_tag"), declared.tag)
        ),
    )
    report.image = str((entry.get("registry") or {}).get("image") or "") or None
    report.image_repo = declared.repo or None
    report.tag = declared.tag
    report.current_version = declared_version(str(entry.get("current_tag") or ""))
    report.current_version_source = "registry"
    report.upstream_version = declared_version(str(entry.get("target_policy") or ""))
    return report


def build_report(
    registry: dict[str, Any],
    fleet: dict[str, Any],
    target_tool: str = "",
    target_host: str = "",
    no_network: bool = False,
    declared_only: bool = False,
) -> dict[str, Any]:
    tools = registry.get("tools") or {}
    if not isinstance(tools, dict):
        tools = {}

    probes: list[HostProbe] = []
    if not declared_only:
        if target_host:
            nodes = fleet.get("nodes") or {}
            if target_host in nodes:
                probes = [probe_host(target_host, nodes[target_host] or {})]
        else:
            probes = probe_hosts(fleet)

    entries: list[tuple[str, dict[str, Any]]] = []
    for tool_id, entry in tools.items():
        if not isinstance(entry, dict):
            entry = {}
        if str(entry.get("update_class") or "") not in ("coolify-service", "docker-service"):
            continue
        if target_tool and target_tool != tool_id:
            continue
        entries.append((str(tool_id), entry))

    if declared_only:
        reports = [
            declared_entry_report(tool_id, entry, fleet)
            for tool_id, entry in entries
        ]
    else:
        with concurrent.futures.ThreadPoolExecutor(
            max_workers=max(1, min(MAX_WORKERS, len(entries) or 1))
        ) as pool:
            futures = [
                pool.submit(evaluate_entry, tool_id, entry, probes, no_network)
                for tool_id, entry in entries
            ]
            reports = [future.result() for future in futures]

    updates = sum(1 for report in reports if report.status == "update_available")
    unverified = sum(
        1 for report in reports if report.status in ("unverified", "not_found", "host_unreachable", "unassigned")
    )
    unpinned = sum(
        1 for report in reports if report.pin in ("floating", "major", "minor", "none", "unparsed")
    )
    matched = sum(1 for report in reports if report.container)
    self_managed = sum(1 for report in reports if report.status == "self_managed")
    built = sum(1 for report in reports if report.status == "built_locally")

    return {
        "schema_version": SCHEMA_VERSION,
        "generated_at": now_utc(),
        "mode": "declared" if declared_only else "live",
        "offline": bool(declared_only or no_network),
        "hosts": [
            {
                "node": probe.node,
                "role": probe.role,
                "alias": probe.alias,
                "reachable": probe.reachable,
                "error": probe.error,
                "containers": len(probe.containers),
            }
            for probe in probes
        ],
        "tools": [report.as_dict() for report in reports],
        "summary": {
            "declared": len(reports),
            "matched": matched,
            "updates_available": updates,
            "up_to_date": sum(1 for report in reports if report.status == "up_to_date"),
            "self_managed": self_managed,
            "built_locally": built,
            "stopped": sum(1 for report in reports if report.status == "stopped"),
            "unpinned": unpinned,
            "unverified": unverified,
            "hosts_reachable": sum(1 for probe in probes if probe.reachable),
            "hosts_total": len(probes),
        },
    }


# ------------------------------------------------------------------------------
# Presentación
# ------------------------------------------------------------------------------

_STATUS_LABEL = {
    "update_available": "🔔 actualizar",
    "up_to_date": "✅ al día",
    "self_managed": "🔁 auto",
    "built_locally": "🏗️ local",
    "not_found": "❔ no localizado",
    "host_unreachable": "❌ host",
    "unassigned": "❔ sin nodo",
    "unverified": "⚠️ sin verificar",
    "stopped": "⏸️ detenido",
    "major_pinned": "📌 pin major",
    "ahead": "⬆️ por delante",
    "declared_only": "📋 declarado",
}

_STATUS_ORDER = {
    "update_available": 0,
    "up_to_date": 1,
    "major_pinned": 2,
    "ahead": 3,
    "self_managed": 4,
    "built_locally": 5,
    "unverified": 6,
    "not_found": 7,
    "host_unreachable": 8,
    "unassigned": 9,
    "stopped": 10,
    "declared_only": 11,
}


def truncate(value: str, width: int) -> str:
    text = value or "-"
    return text if len(text) <= width else text[: max(0, width - 1)] + "…"


def print_table(report: dict[str, Any]) -> None:
    tools = report.get("tools") or []
    hosts = report.get("hosts") or []
    summary = report.get("summary") or {}

    print("=" * 118)
    mode = "DECLARADO (OFFLINE)" if report.get("mode") == "declared" else "LIVE · SOLO LECTURA"
    print(f"  INVENTARIO DE SERVICIOS DESPLEGADOS · {mode} · {report.get('generated_at', '')}")
    print("=" * 118)
    if hosts:
        host_bits = []
        for host in hosts:
            state = "ok" if host.get("reachable") else f"NO ({host.get('error') or 'sin respuesta'})"
            host_bits.append(f"{host.get('node')}[{host.get('role') or '?'}]={state}")
        print("Hosts: " + " · ".join(host_bits))
        print("-" * 118)

    header = (
        f"{'HOST':<12} {'SERVICIO':<22} {'ACTUAL':<14} {'DISPONIBLE':<14} "
        f"{'ESTADO':<18} IMAGEN"
    )
    print(header)
    print("-" * 118)
    ordered = sorted(
        tools,
        key=lambda item: (
            _STATUS_ORDER.get(str(item.get("status")), 99),
            str(item.get("host") or ""),
            str(item.get("tool") or ""),
        ),
    )
    detail = []
    for item in ordered:
        status = str(item.get("status") or "unverified")
        label = _STATUS_LABEL.get(status, status)
        current = str(item.get("current_version") or item.get("tag") or "-")
        upstream = str(item.get("upstream_version") or "-")
        image = str(item.get("image") or "-")
        print(
            f"{truncate(str(item.get('host') or '-'), 12):<12} "
            f"{truncate(str(item.get('display_name') or item.get('tool')), 22):<22} "
            f"{truncate(current, 14):<14} "
            f"{truncate(upstream, 14):<14} "
            f"{truncate(label, 18):<18} "
            f"{truncate(image, 36)}"
        )
        if status in (
            "update_available", "unverified", "not_found", "host_unreachable",
            "unassigned", "stopped",
        ):
            detail.append((item, status, label))
    print("-" * 118)
    if detail:
        for item, status, label in detail:
            reason = str(item.get("reason") or "")
            if status == "update_available":
                source = str(item.get("upstream_source") or "")
                reason = f"{reason} [{source}]" if source else reason
            print(f"  ↳ {item.get('display_name') or item.get('tool')}: {reason}")
        print("-" * 118)
    print(
        "Resumen: "
        f"{summary.get('declared', 0)} declarados · "
        f"{summary.get('matched', 0)} localizados · "
        f"{summary.get('updates_available', 0)} actualizaciones · "
        f"{summary.get('up_to_date', 0)} al día · "
        f"{summary.get('self_managed', 0)} auto · "
        f"{summary.get('unpinned', 0)} sin pin · "
        f"{summary.get('unverified', 0)} sin verificar"
    )
    print("=" * 118)


# ------------------------------------------------------------------------------
# CLI
# ------------------------------------------------------------------------------


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Sonda read-only de servicios desplegados (VPS + Coolify).",
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("--declared", action="store_true", help="solo registro declarado (offline)")
    parser.add_argument("--json", action="store_true", help="salida JSON")
    parser.add_argument("--check", action="store_true", help="exit 1 si hay actualizaciones confirmadas")
    parser.add_argument("--strict", action="store_true", help="exit 2 si hay entradas sin verificar")
    parser.add_argument("--tool", default="", metavar="ID", help="filtra una herramienta del registro")
    parser.add_argument("--host", default="", metavar="NODO", help="filtra un nodo de fleet.yaml")
    parser.add_argument("--no-network", action="store_true", help="SSH sí, upstream no")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    root = repo_root()

    if yaml is None:
        print("❌ PyYAML no está disponible; instala pyyaml para leer el registro.", file=sys.stderr)
        return 2
    try:
        registry = load_registry(root)
    except Exception as exc:
        print(f"❌ No se pudo leer el registro de tooling: {exc}", file=sys.stderr)
        return 2

    fleet = load_fleet(root)
    report = build_report(
        registry,
        fleet,
        target_tool=args.tool,
        target_host=args.host,
        no_network=args.no_network,
        declared_only=args.declared,
    )

    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print_table(report)

    if args.check:
        if report["summary"]["updates_available"] > 0:
            return 1
        if args.strict and report["summary"]["unverified"] > 0:
            return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
