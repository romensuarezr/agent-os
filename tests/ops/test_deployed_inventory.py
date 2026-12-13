#!/usr/bin/env python3
"""Tests offline de deployed-inventory.py (sin SSH, sin red, sin estado del repo).

Cubre: normalización de imágenes, versiones/tags, matching registro-contenedor,
evaluación de estados (fijado, flotante, auto-gestionado, built local, detenido),
modo declarado y CLI con un TOOLING_ROOT_DIR sintético.

Uso: python3 -m unittest tests.ops.test_deployed_inventory -v
  o: python3 tests/ops/test_deployed_inventory.py
"""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "scripts" / "ops" / "deployed-inventory.py"

spec = importlib.util.spec_from_file_location("deployed_inventory", SCRIPT)
mod = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = mod
spec.loader.exec_module(mod)


def make_entry(image="ghcr.io/example/app:latest", **overrides):
    entry = {
        "display_name": "Demo App",
        "update_class": "coolify-service",
        "host_role": "orchestration-and-paas",
        "registry": {"type": "docker-hub", "image": image},
        "self_updates": False,
        "stateful": False,
        "secret_bearing": False,
        "adapter": "scripts/ops/coolify.sh",
    }
    entry.update(overrides)
    return entry


def make_container(image, name="demo", **overrides):
    data = {
        "host": "host-test",
        "name": name,
        "image": image,
        "state": "running",
    }
    data.update(overrides)
    return mod.Container(**data)


def make_probe(containers, node="host-test", role="orchestration-and-paas"):
    return mod.HostProbe(
        node=node,
        role=role,
        alias=node,
        reachable=True,
        containers=containers,
    )


def upstream(version=None, digest=None, status="ok", source="test"):
    parsed = mod.parse_version(version) if version else None
    return mod.Upstream(
        version=version,
        version_pv=parsed,
        source=source,
        status=status,
        digest=digest,
    )


class TestImageRef(unittest.TestCase):
    def test_ghcr_con_tag(self):
        ref = mod.parse_image_ref("ghcr.io/gethomepage/homepage:latest")
        self.assertEqual(ref.host, "ghcr.io")
        self.assertEqual(ref.repo, "gethomepage/homepage")
        self.assertEqual(ref.tag, "latest")
        self.assertFalse(ref.is_id)

    def test_dockerhub_oficial_sin_library(self):
        ref = mod.parse_image_ref("ghost:6-alpine")
        self.assertEqual(ref.host, "docker.io")
        self.assertEqual(ref.repo, "ghost")
        self.assertEqual(ref.tag, "6-alpine")
        self.assertEqual(mod.dockerhub_repo(ref), "library/ghost")

    def test_library_explicita_se_normaliza(self):
        ref = mod.parse_image_ref("docker.io/library/ghost:6")
        self.assertEqual(ref.repo, "ghost")
        self.assertEqual(mod.dockerhub_repo(ref), "library/ghost")

    def test_repo_sin_tag(self):
        ref = mod.parse_image_ref("searxng/searxng")
        self.assertEqual(ref.repo, "searxng/searxng")
        self.assertIsNone(ref.tag)

    def test_digest(self):
        ref = mod.parse_image_ref("ghcr.io/foo/bar@sha256:" + "a" * 64)
        self.assertEqual(ref.repo, "foo/bar")
        self.assertEqual(ref.digest, "sha256:" + "a" * 64)

    def test_registro_con_puerto(self):
        ref = mod.parse_image_ref("localhost:5000/foo/bar:v1")
        self.assertEqual(ref.host, "localhost:5000")
        self.assertEqual(ref.repo, "foo/bar")
        self.assertEqual(ref.tag, "v1")

    def test_image_id_opaco(self):
        ref = mod.parse_image_ref("sha256:" + "b" * 64)
        self.assertTrue(ref.is_id)
        ref = mod.parse_image_ref("9ae590613eef")
        self.assertTrue(ref.is_id)


class TestVersions(unittest.TestCase):
    def test_parse_semver_y_fecha(self):
        self.assertEqual(mod.parse_version("v2.10.0").normalized(), "2.10.0")
        self.assertEqual(mod.parse_version("6-alpine").normalized(), "6")
        self.assertEqual(mod.parse_version("2026.11.2-cccbc9e15").kind, "date")
        self.assertIsNone(mod.parse_version("latest"))

    def test_classify_tag(self):
        self.assertEqual(mod.classify_tag("latest"), "floating")
        self.assertEqual(mod.classify_tag("latest-full"), "floating")
        self.assertEqual(mod.classify_tag("main"), "floating")
        self.assertEqual(mod.classify_tag("6-alpine"), "major")
        self.assertEqual(mod.classify_tag("1.2"), "minor")
        self.assertEqual(mod.classify_tag("v1.2.3"), "pinned")
        self.assertEqual(mod.classify_tag("2026.11.2"), "date")
        self.assertEqual(mod.classify_tag(None), "none")

    def test_compare_versions(self):
        self.assertLess(
            mod.compare_versions(mod.parse_version("3.0.3"), mod.parse_version("3.5.1")),
            0,
        )
        self.assertEqual(
            mod.compare_versions(mod.parse_version("2.10"), mod.parse_version("2.10.0")),
            0,
        )
        self.assertIsNone(
            mod.compare_versions(mod.parse_version("2026.11.2"), mod.parse_version("3.5.1"))
        )

    def test_best_stable_descarta_flotantes_y_prereleases(self):
        best = mod.best_stable_version(
            ["latest", "v7.0.0-rc.1", "6.83", "v6.83.0", "sha-abc123", "2026.12.12"]
        )
        self.assertEqual(best.normalized(), "6.83.0")


class TestMatching(unittest.TestCase):
    def test_match_por_imagen_exacta(self):
        entry = make_entry("ghcr.io/tashfeenahmed/freellmapi:latest")
        container = make_container("ghcr.io/tashfeenahmed/freellmapi:latest")
        score, method = mod.match_container("freellmapi", entry, container)
        self.assertEqual((score, method), (100, "image"))

    def test_match_por_basename(self):
        entry = make_entry("romensuarez/finca-adama:latest")
        container = make_container("finca-adama:latest", name="abc-123")
        score, method = mod.match_container("finca-adama", entry, container)
        self.assertEqual((score, method), (85, "image_basename"))

    def test_match_por_alias_de_proyecto_coolify(self):
        entry = make_entry(
            "outbidapp/outbid:v1.4.0",
            container_aliases=["leaderboard-platform"],
        )
        container = make_container(
            "abc123_web:deadbeef",
            name="web-abc123",
            labels={"coolify.projectName": "leaderboard-platform"},
        )
        score, method = mod.match_container("outbid", entry, container)
        self.assertEqual((score, method), (60, "coolify_project"))

    def test_match_por_nombre_de_contenedor(self):
        entry = make_entry("byteboxapp/bytebox:latest")
        container = make_container("abc123:latest", name="bytebox-abc123")
        score, method = mod.match_container("bytebox", entry, container)
        self.assertGreaterEqual(score, 65)
        self.assertEqual(method, "container_name")

    def test_choose_container_prefiere_running(self):
        entry = make_entry("ghcr.io/example/app:latest")
        exited = make_container("ghcr.io/example/app:latest", name="app-old", state="exited")
        running = make_container("ghcr.io/example/app:latest", name="app-new", state="running")
        chosen, method, candidates = mod.choose_container("demo", entry, [exited, running])
        self.assertEqual(chosen.name, "app-new")
        self.assertEqual(method, "image")
        self.assertEqual(len(candidates), 2)


class TestEvaluateEntry(unittest.TestCase):
    def evaluate(self, entry, container, **kwargs):
        probe = make_probe([container])
        with mock.patch.object(mod, "resolve_upstream", return_value=kwargs.pop("upstream", upstream())):
            return mod.evaluate_entry("demo", entry, [probe], kwargs.pop("no_network", False))

    def test_tag_fijado_con_actualizacion(self):
        entry = make_entry(
            "ghcr.io/umami-software/umami:3.0.3",
            display_name="Umami",
        )
        container = make_container("ghcr.io/umami-software/umami:3.0.3", name="umami")
        report = self.evaluate(entry, container, upstream=upstream("3.5.1"))
        self.assertEqual(report.status, "update_available")
        self.assertEqual(report.current_version, "3.0.3")
        self.assertEqual(report.upstream_version, "3.5.1")
        self.assertEqual(report.action, "update")
        self.assertTrue(report.update_available)

    def test_tag_fijado_al_dia(self):
        entry = make_entry("ghcr.io/umami-software/umami:3.5.1")
        container = make_container("ghcr.io/umami-software/umami:3.5.1")
        report = self.evaluate(entry, container, upstream=upstream("3.5.1"))
        self.assertEqual(report.status, "up_to_date")
        self.assertFalse(report.update_available)

    def test_tag_flotante_digest_distinto(self):
        entry = make_entry("ghcr.io/gethomepage/homepage:latest")
        container = make_container(
            "ghcr.io/gethomepage/homepage:latest",
            repo_digests=["ghcr.io/gethomepage/homepage@sha256:" + "1" * 64],
        )
        report = self.evaluate(
            entry,
            container,
            upstream=upstream("2.10.0", digest="sha256:" + "2" * 64),
        )
        self.assertEqual(report.status, "update_available")
        self.assertEqual(report.action, "update")

    def test_tag_flotante_digest_igual(self):
        entry = make_entry("ghcr.io/gethomepage/homepage:latest")
        digest = "sha256:" + "3" * 64
        container = make_container(
            "ghcr.io/gethomepage/homepage:latest",
            repo_digests=["ghcr.io/gethomepage/homepage@" + digest],
        )
        report = self.evaluate(entry, container, upstream=upstream("2.10.0", digest=digest))
        self.assertEqual(report.status, "up_to_date")
        self.assertEqual(report.action, "none")

    def test_auto_gestionado_no_cuenta_como_actualizacion(self):
        entry = make_entry(
            "coollabsio/coolify:4.7.10",
            display_name="Coolify",
            self_updates=True,
        )
        container = make_container("coollabsio/coolify:4.7.10")
        report = self.evaluate(entry, container, upstream=upstream("4.8.0"))
        self.assertEqual(report.status, "self_managed")
        self.assertEqual(report.action, "none")

    def test_no_network_no_consulta_upstream(self):
        entry = make_entry("ghcr.io/example/app:latest")
        container = make_container("ghcr.io/example/app:latest")
        with mock.patch.object(mod, "resolve_upstream") as mocked:
            report = mod.evaluate_entry("demo", entry, [make_probe([container])], True)
        mocked.assert_not_called()
        self.assertEqual(report.status, "declared_only")
        self.assertEqual(report.action, "verify")

    def test_contenedor_detenido(self):
        entry = make_entry("ghcr.io/example/app:latest")
        container = make_container("ghcr.io/example/app:latest", state="exited")
        report = self.evaluate(entry, container)
        self.assertEqual(report.status, "stopped")
        self.assertEqual(report.action, "verify")

    def test_imagen_construida_en_local(self):
        entry = make_entry("romensuarez/hd-api:latest", display_name="HD API")
        container = make_container("hd-api:latest", name="hd-api-123")
        report = self.evaluate(
            entry,
            container,
            upstream=upstream(status="not_found"),
        )
        self.assertEqual(report.status, "built_locally")
        self.assertEqual(report.action, "none")

    def test_label_oci_implausible_se_descarta(self):
        # Muchas imagenes base declaran la version de Ubuntu (24.04) en el label OCI.
        entry = make_entry("crocodilestick/calibre-web-automated:latest")
        container = make_container(
            "crocodilestick/calibre-web-automated:latest",
            image_labels={"org.opencontainers.image.version": "24.04"},
        )
        report = self.evaluate(entry, container, upstream=upstream("4.0.8"))
        self.assertIsNone(report.current_version)
        self.assertEqual(report.current_version_source, "oci_label_suspect")

    def test_sin_contenedor_reporta_not_found(self):
        entry = make_entry("romensuarez/portfolio:latest")
        report = mod.evaluate_entry(
            "portfolio", entry, [make_probe([make_container("otra/app:latest")])], False
        )
        self.assertEqual(report.status, "not_found")
        self.assertEqual(report.action, "verify")

    def test_host_inaccesible(self):
        entry = make_entry("ghcr.io/example/app:latest")
        probe = mod.HostProbe(
            node="host-test", role="orchestration-and-paas", alias="host-test", reachable=False
        )
        report = mod.evaluate_entry("demo", entry, [probe], False)
        self.assertEqual(report.status, "host_unreachable")


class TestDeclaredReport(unittest.TestCase):
    REGISTRY = {
        "tools": {
            "demo": {
                "display_name": "Demo",
                "update_class": "coolify-service",
                "host_role": "orchestration-and-paas",
                "registry": {"type": "docker-hub", "image": "ghcr.io/example/app:1.2.3"},
                "current_tag": "v1.2.3",
                "target_policy": "v1.2.3",
                "stateful": True,
                "self_updates": False,
                "adapter": "scripts/ops/coolify.sh",
            },
            "cli": {
                "display_name": "CLI",
                "update_class": "local-package",
                "registry": {"type": "npm", "url": "https://example.invalid"},
            },
        }
    }
    FLEET = {"nodes": {"host-test": {"role": "orchestration-and-paas"}}}

    def test_modo_declarado_offline(self):
        report = mod.build_report(self.REGISTRY, self.FLEET, declared_only=True)
        self.assertEqual(report["mode"], "declared")
        self.assertTrue(report["offline"])
        self.assertEqual(report["summary"]["declared"], 1)
        tool = report["tools"][0]
        self.assertEqual(tool["tool"], "demo")
        self.assertEqual(tool["host"], "host-test")
        self.assertEqual(tool["current_version"], "1.2.3")
        self.assertEqual(tool["status"], "declared_only")

    def test_filtro_por_herramienta(self):
        report = mod.build_report(
            self.REGISTRY, self.FLEET, target_tool="cli", declared_only=True
        )
        self.assertEqual(report["summary"]["declared"], 0)


class TestCli(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        (root / ".agents" / "config").mkdir(parents=True)
        (root / ".agents" / "config" / "tooling-registry.yaml").write_text(
            "\n".join(
                [
                    "tools:",
                    "  demo:",
                    "    display_name: Demo",
                    "    update_class: docker-service",
                    "    host_role: orchestration-and-paas",
                    "    registry:",
                    "      type: docker-hub",
                    "      image: ghcr.io/example/app:1.2.3",
                    "    current_tag: v1.2.3",
                    "    target_policy: v1.2.3",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        (root / ".agents" / "config" / "fleet.yaml").write_text(
            "nodes:\n  host-test:\n    role: orchestration-and-paas\n",
            encoding="utf-8",
        )

    def tearDown(self):
        self.tmp.cleanup()

    def run_cli(self, *args):
        env = dict(os.environ)
        env["TOOLING_ROOT_DIR"] = self.tmp.name
        return subprocess.run(
            [sys.executable, str(SCRIPT), *args],
            capture_output=True,
            text=True,
            env=env,
            check=False,
            timeout=30,
        )

    def test_declared_json(self):
        result = self.run_cli("--declared", "--json")
        self.assertEqual(result.returncode, 0, result.stderr)
        payload = json.loads(result.stdout)
        self.assertEqual(payload["mode"], "declared")
        self.assertEqual(payload["tools"][0]["tool"], "demo")
        self.assertEqual(payload["tools"][0]["host"], "host-test")

    def test_declared_check_sin_actualizaciones(self):
        result = self.run_cli("--declared", "--check")
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_tool_desconocida_no_falla(self):
        result = self.run_cli("--declared", "--json", "--tool", "inexistente")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout)["summary"]["declared"], 0)


if __name__ == "__main__":
    unittest.main()
