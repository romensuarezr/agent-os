#!/usr/bin/env python3
"""Tests offline de opencode-models-cleanup.py (sin red ni OpenCode real).

Cubre: parseo jsonc, deteccion de gratuitos, clasificacion de proveedores,
TTL del apply-from-log y heuristica de reintentos transitorios.

Uso: python3 -m unittest tests.ops.test_opencode_models_cleanup -v
  o: python3 tests/ops/test_opencode_models_cleanup.py
"""
import contextlib
import importlib.util
import io
import json
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from typing import Any, Dict, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "scripts" / "ops" / "opencode-models-cleanup.py"

spec = importlib.util.spec_from_file_location("cleanup", SCRIPT)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


def days_ago(n):
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(time.time() - n * 86400))


class TestReadJsonc(unittest.TestCase):
    def _parse(self, text):
        with tempfile.TemporaryDirectory() as td:
            p = Path(td) / "opencode.jsonc"
            p.write_text(text)
            return mod.read_jsonc(p)

    def test_comments_and_trailing_commas(self):
        cfg = self._parse("""{
          // comentario de linea
          "model": "openrouter/free",
          /* bloque
             multilinea */
          "disabled_providers": ["groq",],
          "provider": {"x": {"baseURL": "http://h/v1",},},
        }""")
        self.assertEqual(cfg["model"], "openrouter/free")
        self.assertEqual(cfg["disabled_providers"], ["groq"])
        self.assertEqual(cfg["provider"]["x"]["baseURL"], "http://h/v1")

    def test_url_survives_comment_stripping(self):
        cfg = self._parse('{"baseURL": "https://api.example.com/v1"}')
        self.assertEqual(cfg["baseURL"], "https://api.example.com/v1")

    def test_missing_file_raises(self):
        with self.assertRaises(OSError):
            mod.read_jsonc(Path("/nonexistent/opencode.jsonc"))


class TestFreeReason(unittest.TestCase):
    def test_suffix_colon_free(self):
        self.assertEqual(mod.free_reason("unorouter", "glm-4.5-flash:free", {}),
                         "sufijo-:free")

    def test_router_slash_free(self):
        self.assertEqual(mod.free_reason("openrouter", "openrouter/free", {}),
                         "router-/free")

    def test_suffix_dash_free(self):
        self.assertEqual(mod.free_reason("opencode", "flint-v1.1-free", {}),
                         "sufijo--free")

    def test_openrouter_precio0(self):
        or_cat = {"x/y:free": {"precio0": True}}
        self.assertEqual(mod.free_reason("openrouter", "x/y:free", or_cat), "precio0")

    def test_openrouter_precio0_sin_sufijo(self):
        or_cat = {"vendor/model": {"precio0": True}}
        self.assertEqual(mod.free_reason("openrouter", "vendor/model", or_cat), "precio0")

    def test_verified_list_beats_suffix(self):
        self.assertEqual(mod.free_reason("freellmapi", "auto:codigo", {}), "verificado")

    def test_omniroute_rutas_verificadas(self):
        for mid in ("hermes", "nvidia/poolside/laguna-xs-2.1",
                    "openrouter/nvidia/nemotron-3-ultra-550b-a55b:free-high"):
            self.assertEqual(mod.free_reason("omniroute", mid, {}), "verificado")

    def test_paid_model_no_free(self):
        self.assertIsNone(mod.free_reason("openrouter", "vendor/model-pro", {}))
        self.assertIsNone(mod.free_reason("groq", "openai/gpt-oss-120b", {}))


class TestClassifyProvider(unittest.TestCase):
    def test_disabled(self):
        self.assertEqual(
            mod.classify_provider("groq", ["groq"], {}, ["db:credential"], [{"id": "a"}]),
            "disabled")

    def test_probe_ok_beats_no_creds(self):
        probes = {"m": {"status": "tool_ok", "error": None}}
        self.assertEqual(
            mod.classify_provider("opencode", [], probes, [], [{"id": "m"}]), "usable")

    def test_mal_configurado_con_creds(self):
        probes = {"m": {"status": "fallo", "error": "This token has no access to model"}}
        self.assertEqual(
            mod.classify_provider("unorouter", [], probes, ["db:credential"], [{"id": "m"}]),
            "mal_configurado")

    def test_sin_credenciales_probe_auth(self):
        probes = {"m": {"status": "fallo", "error": "unauthorized: invalid api key"}}
        self.assertEqual(
            mod.classify_provider("x", [], probes, [], [{"id": "m"}]), "sin_credenciales")

    def test_error_proveedor_no_auth(self):
        probes = {"m": {"status": "fallo", "error": "upstream exploded weirdly"}}
        self.assertEqual(
            mod.classify_provider("x", [], probes, ["db:credential"], [{"id": "m"}]),
            "error_proveedor")

    def test_sin_credenciales_sin_probe(self):
        self.assertEqual(
            mod.classify_provider("x", [], {}, [], [{"id": "m"}]), "sin_credenciales")

    def test_solo_pago(self):
        self.assertEqual(
            mod.classify_provider("x", [], {}, ["env:KEY"], []), "solo_pago")

    def test_usable_sin_probe(self):
        self.assertEqual(
            mod.classify_provider("x", [], {}, ["env:KEY"], [{"id": "m"}]),
            "usable_sin_probe")


class TestApplyFromLogTTL(unittest.TestCase):
    def _cands(self, *ids):
        return [{"id": i} for i in ids]

    def test_fresco_elegible(self):
        logs = {("freellmapi", "auto"): {"status": "tool_ok", "date": days_ago(1)}}
        out = mod.eligible_from_log(self._cands("auto"), logs, "freellmapi", 7)
        self.assertEqual([c["id"] for c in out], ["auto"])

    def test_caducado_excluido(self):
        logs = {("freellmapi", "auto"): {"status": "tool_ok", "date": days_ago(30)}}
        out = mod.eligible_from_log(self._cands("auto"), logs, "freellmapi", 7)
        self.assertEqual(out, [])

    def test_ttl_personalizado(self):
        logs = {("freellmapi", "auto"): {"status": "tool_ok", "date": days_ago(30)}}
        out = mod.eligible_from_log(self._cands("auto"), logs, "freellmapi", 60)
        self.assertEqual([c["id"] for c in out], ["auto"])

    def test_fallo_excluido_y_sin_registro(self):
        logs = {("freellmapi", "a"): {"status": "fallo", "date": days_ago(0)}}
        out = mod.eligible_from_log(self._cands("a", "b"), logs, "freellmapi", 7)
        self.assertEqual(out, [])

    def test_edad_de_veredicto(self):
        self.assertAlmostEqual(mod.probe_age_days({"date": days_ago(2)}), 2.0, delta=0.02)
        self.assertIsNone(mod.probe_age_days({"date": "no-fecha"}))
        self.assertIsNone(mod.probe_age_days({}))


class TestTransientAndZeroPrice(unittest.TestCase):
    def test_transitorio_timeout_y_5xx(self):
        self.assertTrue(mod.is_transient_probe({"status": "timeout", "error": "timeout 150s"}))
        self.assertTrue(mod.is_transient_probe({"status": "fallo", "error": "HTTP 502: upstream"}))
        self.assertTrue(mod.is_transient_probe({"status": "fallo", "error": "HTTP 503: circuit breaker is open"}))

    def test_no_transitorio_429_401_ok(self):
        self.assertFalse(mod.is_transient_probe({"status": "fallo", "error": "HTTP 429: quota"}))
        self.assertFalse(mod.is_transient_probe({"status": "fallo", "error": "HTTP 401: bad key"}))
        self.assertFalse(mod.is_transient_probe({"status": "tool_ok", "error": None}))

    def test_precio_cero(self):
        self.assertTrue(mod.is_zero_price({"pricing": {"prompt": "0", "completion": "0"}}))
        self.assertTrue(mod.is_zero_price({"is_free": True}))
        self.assertFalse(mod.is_zero_price({"pricing": {"prompt": "0.1"}}))
        self.assertFalse(mod.is_zero_price({"id": "x"}))


class TestDeclaredContext(unittest.TestCase):
    def test_lee_limit_context_de_ambas_secciones(self):
        cfg = {
            "provider": {"freellmapi": {"models": {
                "auto": {"limit": {"context": 104857}}}}},
            "providers": {"openrouter": {"models": {
                "a/b:free": {"disabled": True}}}},
        }
        self.assertEqual(mod.declared_context(cfg, "freellmapi", "auto"), 104857)
        self.assertIsNone(mod.declared_context(cfg, "openrouter", "a/b:free"))
        self.assertIsNone(mod.declared_context(cfg, "freellmapi", "ausente"))


class TestFixContextsLookup(unittest.TestCase):
    def test_exacto_models_dev(self):
        dev = {"openrouter": {"a/b:free": {"context": 262144}}}
        ctx, src = mod.lookup_catalog_context("openrouter", "a/b:free", dev, {}, {})
        self.assertEqual((ctx, src), (262144, "models.dev:openrouter"))

    def test_fuzzy_sufijo_unico(self):
        dev = {"google": {"google/gemini-flash-lite": {"context": 1048576}}}
        ctx, src = mod.lookup_catalog_context("freellmapi", "gemini-flash-lite", dev, {}, {})
        self.assertEqual(ctx, 1048576)
        self.assertIn("models.dev", src)

    def test_fuzzy_prefijo_gateway(self):
        dev = {"poolside": {"laguna-xs-2.1": {"context": 262144}}}
        ctx, _ = mod.lookup_catalog_context(
            "omniroute", "nvidia/poolside/laguna-xs-2.1", dev, {}, {})
        self.assertEqual(ctx, 262144)

    def test_ambiguo_distintos_ctx(self):
        dev = {"p1": {"m/x": {"context": 100}}, "p2": {"m/x": {"context": 200}}}
        ctx, src = mod.lookup_catalog_context("omniroute", "x", dev, {}, {})
        self.assertIsNone(ctx)
        self.assertIn("ambiguo", src)

    def test_fallback_gateway_y_sin_dato(self):
        gw = {"freellmapi": {"auto": 104857}}
        ctx, src = mod.lookup_catalog_context("freellmapi", "auto", {}, {}, gw)
        self.assertEqual((ctx, src), (104857, "gateway"))
        ctx, src = mod.lookup_catalog_context("freellmapi", "nada", {}, {}, gw)
        self.assertIsNone(ctx)

    def test_prefijo_proveedor_resuelve_ambiguedad(self):
        dev = {"nvidia": {"laguna-xs-2.1": {"context": 262144}},
               "ovhcloud": {"laguna-xs-2.1": {"context": 131072}}}
        ctx, src = mod.lookup_catalog_context(
            "omniroute", "nvidia/poolside/laguna-xs-2.1", dev, {}, {})
        self.assertEqual((ctx, src), (262144, "models.dev:nvidia"))

    def test_estimados_selecciona_solo_marcados(self):
        cfg = {"provider": {"freellmapi": {"models": {
            "a": {"name": "FreeLLMAPI a (contexto estimado)", "limit": {"context": 104857}},
            "b": {"name": "FreeLLMAPI b (rotacion $0)", "limit": {"context": 800000}},
        }}}}
        rows = mod.estimated_context_models(cfg)
        self.assertEqual([(p, m) for _, p, m, _ in rows], [("freellmapi", "a")])


class TestProbeTemporary(unittest.TestCase):
    def test_tool_ok_no_es_temporal(self):
        self.assertIsNone(mod.probe_temporary_reason({"status": "tool_ok"}))

    def test_429_es_rate_limit_temporal(self):
        self.assertEqual(
            mod.probe_temporary_reason(
                {"status": "fallo", "error": "HTTP 429: too many requests"}),
            "rate_limit")

    def test_cuota_gratuita_y_cooling_down_son_temporales(self):
        for err in ("Error: Free usage limit reached. Connect a provider",
                    "HTTP 429: 8 keys are paused by provider free limits"):
            self.assertEqual(
                mod.probe_temporary_reason({"status": "fallo", "error": err}),
                "rate_limit")
        self.assertEqual(
            mod.probe_temporary_reason(
                {"status": "fallo",
                 "error": "All credentials for model are cooling down"}),
            "cooldown")

    def test_fallo_duro_no_es_temporal(self):
        self.assertIsNone(
            mod.probe_temporary_reason(
                {"status": "fallo", "error": "401 invalid api key"}))

    def test_solo_fallos_duros_deshabilitan(self):
        self.assertFalse(mod.probes_all_hard_fail({}))
        self.assertFalse(mod.probes_all_hard_fail(
            {"a": {"status": "tool_ok"}}))
        self.assertFalse(mod.probes_all_hard_fail(
            {"a": {"status": "fallo", "error": "HTTP 429 too many requests"}}))
        self.assertFalse(mod.probes_all_hard_fail({
            "a": {"status": "fallo", "error": "401"},
            "b": {"status": "fallo", "error": "429"},
        }))
        self.assertTrue(mod.probes_all_hard_fail(
            {"a": {"status": "fallo", "error": "401"}}))


class TestExistingDisabledModels(unittest.TestCase):
    def test_union_de_ambas_secciones(self):
        cfg = {
            "provider": {"p": {"models": {"a": {"disabled": True}}}},
            "providers": {"p": {"models": {"b": {"disabled": True}, "c": {}}}},
        }
        self.assertEqual(mod.existing_disabled_models(cfg, "p"), {"a", "b"})


class TestDefaultInventoryPath(unittest.TestCase):
    def test_apunta_al_repo_actual(self):
        p = mod.default_inventory_path()
        self.assertTrue(p.is_absolute())
        self.assertEqual(p.parts[-3:],
                         (".agents", "config", "model-inventory.yaml"))


class TestWriteInventory(unittest.TestCase):
    def test_solo_gratuitos_sin_secretos_y_rate_limit_temporal(self):
        results = [{
            "provider": "openrouter",
            "models_visible": 2,
            "free_candidates": [],
            "credentials": "auth.json",
            "classification": "usable_sin_probe",
        }]
        selector = {"openrouter": ["vendor/free-model:free", "vendor/paid-model"]}
        cfg = {"provider": {"openrouter": {
            "options": {"apiKey": "sk-secret", "baseURL": "https://secret.example/v1"},
            "models": {"vendor/free-model:free": {
                "name": "Free Model",
                "tool_call": True,
                "limit": {"context": 32768, "output": 4096},
            }},
        }}}
        logs = {("openrouter", "vendor/free-model:free"): {
            "status": "fallo",
            "error": "HTTP 429: too many requests",
            "date": time.strftime("%Y-%m-%dT%H:%M:%S"),
            "rate_limit": {"retry-after": "30"},
            "served_model": None,
        }}
        or_cat = {
            "vendor/free-model:free": {
                "context_length": 65536, "output_length": 8192, "tools": True,
                "precio0": True, "pricing": {"prompt": "0", "completion": "0"},
            },
            "vendor/paid-model": {
                "context_length": 4096, "output_length": 1024, "tools": False,
                "precio0": False, "pricing": {"prompt": "0.001", "completion": "0.002"},
            },
        }
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / "inventory.json"
            written = mod.write_inventory(out, results, selector, cfg, logs,
                                          or_cat, {}, {})
            text = Path(written).read_text()
            data = json.loads(text)
        self.assertEqual(Path(written), out)
        self.assertEqual(data["free_models"], 1)
        prov = data["providers"]["openrouter"]
        self.assertEqual(prov["models_free"], 1)
        self.assertEqual([m["id"] for m in prov["models"]],
                         ["vendor/free-model:free"])
        entry = prov["models"][0]
        self.assertEqual(entry["context"], 65536)
        self.assertEqual(entry["context_source"], "openrouter")
        self.assertEqual(entry["declared_context"], 32768)
        self.assertEqual(entry["declared_output"], 4096)
        self.assertEqual(entry["declared_tools"], True)
        self.assertEqual(entry["probe"]["status"], "fallo")
        self.assertEqual(entry["probe"]["temporary"], "rate_limit")
        self.assertNotIn("sk-secret", text)
        self.assertNotIn("secret.example", text)
        self.assertNotIn("paid-model", text)

    def test_modalities_y_reasoning_openrouter(self):
        """write_inventory incluye modalities y reasoning desde OpenRouter architecture/capabilities."""
        results = [{
            "provider": "openrouter",
            "models_visible": 2,
            "free_candidates": [],
            "credentials": "env:KEY",
            "classification": "usable_sin_probe",
        }]
        selector = {"openrouter": ["vendor/vision-model:free", "vendor/text-model:free"]}
        cfg = {"provider": {"openrouter": {
            "options": {"apiKey": "sk-test"},
            "models": {"vendor/vision-model:free": {"name": "Vision"}},
        }}}
        logs = {}
        or_cat = {
            "vendor/vision-model:free": {
                "context_length": 131072, "output_length": 8192, "tools": True,
                "precio0": True, "pricing": {"prompt": "0", "completion": "0"},
                "architecture": {"input_modalities": ["text", "image"]},
                "capabilities": {"reasoning": True},
                "supported_parameters": ["reasoning"],
            },
            "vendor/text-model:free": {
                "context_length": 32768, "output_length": 4096, "tools": True,
                "precio0": True, "pricing": {"prompt": "0", "completion": "0"},
                "architecture": {"input_modalities": ["text"]},
                "capabilities": {"reasoning": False},
                "supported_parameters": [],
            },
        }
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / "inventory.json"
            written = mod.write_inventory(out, results, selector, cfg, logs,
                                          or_cat, {}, {})
            data = json.loads(out.read_text())
        prov = data["providers"]["openrouter"]
        entries = {e["id"]: e for e in prov["models"]}
        # vision model
        v = entries["vendor/vision-model:free"]
        self.assertEqual(v["modalities"], ["text", "image"])
        self.assertEqual(v["reasoning"], True)
        # text model
        t = entries["vendor/text-model:free"]
        self.assertEqual(t["modalities"], ["text"])
        self.assertEqual(t["reasoning"], False)

    def test_modalities_y_reasoning_gateway(self):
        """write_inventory incluye modalities y reasoning desde catálogo gateway (freellmapi/omniroute)."""
        results = [{
            "provider": "freellmapi",
            "models_visible": 2,
            "free_candidates": [],
            "credentials": "env:KEY",
            "classification": "usable_sin_probe",
        }]
        # auto:vision SI está en KNOWN_FREE["freellmapi"]; auto/text tambien
        # se incluye via sufijo? No: usamos gemini-3.5-flash (verificado) como texto.
        selector = {"freellmapi": ["auto:vision", "gemini-3.5-flash"]}
        cfg = {"provider": {"freellmapi": {
            "options": {"baseURL": "http://gw/v1", "apiKey": "sk-test"},
            "models": {},
        }}}
        logs = {}
        # Mock gateway_catalog to return items with input_modalities
        original_gateway_catalog = mod.gateway_catalog
        def mock_gateway_catalog(pcfg):
            return [
                {"id": "auto:vision", "input_modalities": ["Text", "IMAGE"], "capabilities": {"reasoning": True}},
                {"id": "gemini-3.5-flash", "modalities": ["text"], "supported_parameters": []},
            ]
        mod.gateway_catalog = mock_gateway_catalog
        try:
            with tempfile.TemporaryDirectory() as td:
                out = Path(td) / "inventory.json"
                written = mod.write_inventory(out, results, selector, cfg, logs,
                                              {}, {}, {})
                data = json.loads(out.read_text())
        finally:
            mod.gateway_catalog = original_gateway_catalog
        prov = data["providers"]["freellmapi"]
        entries = {e["id"]: e for e in prov["models"]}
        self.assertEqual(set(entries.keys()), {"auto:vision", "gemini-3.5-flash"})
        v = entries["auto:vision"]
        self.assertEqual(v["modalities"], ["text", "image"])
        self.assertEqual(v["reasoning"], True)
        t = entries["gemini-3.5-flash"]
        self.assertEqual(t["modalities"], ["text"])
        self.assertEqual(t["reasoning"], False)

    def test_modalities_heuristica_vision_en_id(self):
        """Si no hay fuente explícita, heurística 'vision' en id da ['text','image']."""
        results = [{
            "provider": "opencode",
            "models_visible": 1,
            "free_candidates": [],
            "credentials": "env:KEY",
            "classification": "usable_sin_probe",
        }]
        selector = {"opencode": ["my-vision-model:free"]}
        cfg = {"provider": {"opencode": {
            "options": {"apiKey": "sk-test"},
            "models": {},
        }}}
        logs = {}
        or_cat = {}
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / "inventory.json"
            written = mod.write_inventory(out, results, selector, cfg, logs,
                                          or_cat, {}, {})
            data = json.loads(out.read_text())
        entry = data["providers"]["opencode"]["models"][0]
        # Sin fuente explícita, la heurística detecta "vision" en el id
        self.assertEqual(entry["modalities"], ["text", "image"])
        self.assertIsNone(entry["reasoning"])

    def test_modalities_none_si_sin_fuente_ni_vision(self):
        """Sin fuente explícita ni 'vision' en id, modalities es None (no default text)."""
        results = [{
            "provider": "opencode",
            "models_visible": 1,
            "free_candidates": [],
            "credentials": "env:KEY",
            "classification": "usable_sin_probe",
        }]
        selector = {"opencode": ["generic-model:free"]}
        cfg = {"provider": {"opencode": {
            "options": {"apiKey": "sk-test"},
            "models": {},
        }}}
        logs = {}
        or_cat = {}
        with tempfile.TemporaryDirectory() as td:
            out = Path(td) / "inventory.json"
            written = mod.write_inventory(out, results, selector, cfg, logs,
                                          or_cat, {}, {})
            data = json.loads(out.read_text())
        entry = data["providers"]["opencode"]["models"][0]
        self.assertIsNone(entry["modalities"])
        self.assertIsNone(entry["reasoning"])


class TestProbeMissing(unittest.TestCase):
    """Tests offline para --probe-missing (mockeando probe_e2e y append_probe_log)."""

    _PATCHED = ("probe_e2e", "append_probe_log", "latest_probe_records",
                "selector_providers", "read_jsonc", "credential_sources",
                "openrouter_catalog", "models_dev_catalog", "auth_providers",
                "db_credential_providers", "gateway_catalog", "SENTINEL_PATH")

    def setUp(self):
        self._orig = {name: getattr(mod, name) for name in self._PATCHED}
        self._td = tempfile.TemporaryDirectory()
        mod.SENTINEL_PATH = Path(self._td.name) / "sentinel.txt"

    def tearDown(self):
        for name, value in self._orig.items():
            setattr(mod, name, value)
        self._td.cleanup()

    def _run_main(self, *extra):
        old_argv = sys.argv
        sys.argv = ["cleanup", "--check", "--probe-missing",
                    "--probe-max-age", "7", "--pause", "0", *extra]
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                return mod.main()
        finally:
            sys.argv = old_argv

    def test_probe_missing_none_and_expired(self):
        """Prueba modelos con probe None y caducados (>= probe_max_age) en proveedores no-gateway."""
        # Mock: selector devuelve openrouter y opencode con modelos gratuitos
        mod.selector_providers = lambda: {
            "openrouter": ["modelo1:free", "modelo2:free", "modelo3:free"],
            "opencode": ["modelo4:free", "modelo5:free"],
            "unorouter": ["modelo6:free"],
        }
        mod.read_jsonc = lambda p: {"disabled_providers": []}
        mod.credential_sources = lambda *a, **k: ["env:KEY"]
        mod.openrouter_catalog = lambda: {
            "modelo1:free": {"precio0": True, "context_length": 32768, "output_length": 4096, "tools": True, "pricing": {}},
            "modelo2:free": {"precio0": True, "context_length": 32768, "output_length": 4096, "tools": True, "pricing": {}},
            "modelo3:free": {"precio0": True, "context_length": 32768, "output_length": 4096, "tools": True, "pricing": {}},
        }
        mod.models_dev_catalog = lambda: {
            "opencode": {"modelo4:free": {"context": 8192, "output": 2048, "tools": True, "cost": None}},
            "unorouter": {"modelo6:free": {"context": 16384, "output": 4096, "tools": True, "cost": None}},
        }

        # Mock probe_e2e: devuelve tool_ok para modelo1, fallo para modelo2, timeout para modelo3
        call_log = []
        def mock_probe_e2e(provider, model_id):
            call_log.append((provider, model_id))
            if model_id == "modelo1:free":
                return {"status": "tool_ok", "error": None, "date": "2026-01-01T00:00:00", "rate_limit": None, "tool": "read", "served_model": None}
            if model_id == "modelo2:free":
                return {"status": "fallo", "error": "upstream error", "date": "2026-01-01T00:00:00", "rate_limit": None, "tool": None, "served_model": None}
            if model_id == "modelo3:free":
                return {"status": "timeout", "error": "timeout 150s", "date": "2026-01-01T00:00:00", "rate_limit": None, "tool": None, "served_model": None}
            if model_id == "modelo4:free":
                return {"status": "tool_ok", "error": None, "date": "2026-01-01T00:00:00", "rate_limit": None, "tool": "read", "served_model": None}
            if model_id == "modelo5:free":
                return {"status": "timeout", "error": "timeout 150s", "date": "2026-01-01T00:00:00", "rate_limit": None, "tool": None, "served_model": None}
            if model_id == "modelo6:free":
                return {"status": "tool_ok", "error": None, "date": "2026-01-01T00:00:00", "rate_limit": None, "tool": "read", "served_model": None}
            return {"status": "fallo", "error": "unknown", "date": "2026-01-01T00:00:00", "rate_limit": None}

        log_records = []
        def mock_append_probe_log(rec):
            log_records.append(rec)

        # latest_logs: modelo1 vigente (1 dia), modelo2 sin registro (None), modelo3 caducado (30 dias)
        def mock_latest_probe_records():
            return {
                ("openrouter", "modelo1:free"): {"status": "tool_ok", "date": days_ago(1), "error": None, "rate_limit": None, "tool": "read"},
                ("openrouter", "modelo3:free"): {"status": "tool_ok", "date": days_ago(30), "error": None, "rate_limit": None, "tool": "read"},
                # modelo2:free no tiene registro
                # opencode modelos no tienen registro
            }

        mod.probe_e2e = mock_probe_e2e
        mod.append_probe_log = mock_append_probe_log
        mod.latest_probe_records = mock_latest_probe_records

        rc = self._run_main()

        self.assertEqual(rc, 0)
        # Verificar que se llamo probe_e2e para modelos sin probe (modelo2) y caducado (modelo3)
        # y para opencode (modelo4, modelo5) y unorouter (modelo6)
        called = {(p, m) for p, m in call_log}
        self.assertIn(("openrouter", "modelo2:free"), called)  # sin probe
        self.assertIn(("openrouter", "modelo3:free"), called)  # caducado (30 dias > 7)
        self.assertIn(("opencode", "modelo4:free"), called)    # sin probe
        self.assertIn(("opencode", "modelo5:free"), called)    # sin probe
        self.assertIn(("unorouter", "modelo6:free"), called)   # sin probe
        # modelo1 NO debe reprobarse (probe vigente < 7 dias)
        self.assertNotIn(("openrouter", "modelo1:free"), called)
        # Verificar logs registrados
        self.assertTrue(len(log_records) >= 5)

    def test_probe_missing_transient_keeps_visible(self):
        """Ante rate_limit/timeout, el modelo se conserva con estado temporary (no se oculta)."""
        mod.selector_providers = lambda: {
            "openrouter": ["modelo_timeout:free"],
        }
        mod.read_jsonc = lambda p: {"disabled_providers": []}
        mod.credential_sources = lambda *a, **k: ["env:KEY"]
        mod.openrouter_catalog = lambda: {
            "modelo_timeout:free": {"precio0": True, "context_length": 32768, "output_length": 4096, "tools": True, "pricing": {}},
        }
        mod.models_dev_catalog = lambda: {}

        call_count = {"n": 0}
        def mock_probe_e2e(provider, model_id):
            call_count["n"] += 1
            if call_count["n"] == 1:
                return {"status": "timeout", "error": "timeout 150s", "date": "2026-01-01T00:00:00", "rate_limit": None, "tool": None, "served_model": None}
            # Reintento: sigue siendo timeout (transitorio)
            return {"status": "timeout", "error": "timeout 150s", "date": "2026-01-01T00:00:01", "rate_limit": None, "tool": None, "served_model": None}

        log_records = []
        def mock_append_probe_log(rec):
            log_records.append(rec)

        def mock_latest_probe_records():
            return {}

        mod.probe_e2e = mock_probe_e2e
        mod.append_probe_log = mock_append_probe_log
        mod.latest_probe_records = mock_latest_probe_records

        rc = self._run_main()

        self.assertEqual(rc, 0)
        # Dos llamadas: inicial + reintento unico ante fallo transitorio
        self.assertEqual(call_count["n"], 2)
        self.assertEqual(len(log_records), 1)  # solo el resultado final tras reintento
        last_rec = log_records[-1]
        self.assertEqual(last_rec["status"], "timeout")
        self.assertEqual(last_rec["attempts"], 2)
        # Sigue transitorio -> temporary: el modelo se conserva visible (sin --apply
        # no hay cambios de config y rc=0; el inventario lo marca temporary).
        self.assertEqual(mod.probe_temporary_reason(last_rec), "timeout")

    def test_probe_missing_rate_limit_temporary_and_inventory(self):
        """Ante 429: sin reintento (no transitorio para is_transient_probe),
        el modelo sigue visible y el inventario lo marca temporary al instante."""
        mod.selector_providers = lambda: {"openrouter": ["modelo_429:free"]}
        mod.read_jsonc = lambda p: {"disabled_providers": []}
        mod.credential_sources = lambda *a, **k: ["env:KEY"]
        mod.openrouter_catalog = lambda: {
            "modelo_429:free": {"precio0": True, "context_length": 32768,
                                "output_length": 4096, "tools": True, "pricing": {}},
        }
        mod.models_dev_catalog = lambda: {}
        mod.latest_probe_records = lambda: {}

        calls = []

        def mock_probe_e2e(provider, model_id):
            calls.append((provider, model_id))
            return {"status": "fallo", "error": "HTTP 429: too many requests",
                    "date": time.strftime("%Y-%m-%dT%H:%M:%S"),
                    "rate_limit": {"retry-after": "30"}, "tool": None,
                    "served_model": None}

        log_records = []
        mod.probe_e2e = mock_probe_e2e
        mod.append_probe_log = log_records.append

        with tempfile.TemporaryDirectory() as td:
            inv = Path(td) / "inv.json"
            rc = self._run_main("--inventory-out", str(inv))
            data = json.loads(inv.read_text())
        self.assertEqual(rc, 0)
        # is_transient_probe no reintenta 429: una sola llamada, un registro.
        self.assertEqual(calls, [("openrouter", "modelo_429:free")])
        self.assertEqual(len(log_records), 1)
        self.assertEqual(mod.probe_temporary_reason(log_records[0]), "rate_limit")
        # El inventario refleja el veredicto recien guardado y conserva el modelo.
        entries = data["providers"]["openrouter"]["models"]
        self.assertEqual([e["id"] for e in entries], ["modelo_429:free"])
        self.assertEqual(entries[0]["probe"]["status"], "fallo")
        self.assertEqual(entries[0]["probe"]["temporary"], "rate_limit")


class TestProbeE2EStatusMapping(unittest.TestCase):
    """Tests offline para probe_e2e verificando mapeo de status rate_limit/cooldown."""

    _PATCHED = ("subprocess", "SENTINEL_PATH")

    def setUp(self):
        self._orig_subprocess = mod.subprocess
        self._orig_sentinel = mod.SENTINEL_PATH
        self._td = tempfile.TemporaryDirectory()
        mod.SENTINEL_PATH = Path(self._td.name) / "sentinel.txt"
        mod.SENTINEL_PATH.write_text(mod.SENTINEL_TOKEN + "\n")

    def tearDown(self):
        mod.subprocess = self._orig_subprocess
        mod.SENTINEL_PATH = self._orig_sentinel
        self._td.cleanup()

    def _mock_run(self, stdout="", stderr="", returncode=0, raise_timeout=False):
        class MockResult:
            def __init__(self, stdout, stderr, returncode):
                self.stdout = stdout
                self.stderr = stderr
                self.returncode = returncode

        def mock_run(cmd, capture_output=True, text=True, timeout=150):
            if raise_timeout:
                raise subprocess.TimeoutExpired(cmd, timeout)
            return MockResult(stdout, stderr, returncode)

        mod.subprocess = type("", (), {"run": staticmethod(mock_run), "TimeoutExpired": subprocess.TimeoutExpired})()

    def test_probe_e2e_rate_limit_free_models_per_day(self):
        """probe_e2e devuelve rate_limit ante 'Rate limit exceeded: free-models-per-day-high-balance'."""
        self._mock_run(
            stdout="",
            stderr="Error: Rate limit exceeded: free-models-per-day-high-balance\n"
        )
        res = mod.probe_e2e("openrouter", "google/gemma-4-31b-it:free")
        self.assertEqual(res["status"], "rate_limit")
        self.assertIn("free-models-per-day", res["error"].lower())
        self.assertIsNone(res["rate_limit"])

    def test_probe_e2e_rate_limit_other_indicators(self):
        """probe_e2e devuelve rate_limit ante otros indicadores de rate limit."""
        for indicator in [
            "free usage limit reached",
            "too many requests",
            "429",
            "paused by provider free limits",
        ]:
            with self.subTest(indicator=indicator):
                self._mock_run(stderr=f"Error: {indicator}\n")
                res = mod.probe_e2e("openrouter", "model:free")
                self.assertEqual(res["status"], "rate_limit", f"falló para: {indicator}")

    def test_probe_e2e_cooldown_empty_completion(self):
        """probe_e2e devuelve cooldown ante 'empty_completion'."""
        self._mock_run(
            stdout="",
            stderr="Error: empty_completion from provider\n"
        )
        res = mod.probe_e2e("omniroute", "gratuito")
        self.assertEqual(res["status"], "cooldown")
        self.assertIn("empty_completion", res["error"].lower())
        self.assertIsNone(res["rate_limit"])

    def test_probe_e2e_cooldown_other_indicators(self):
        """probe_e2e devuelve cooldown ante otros indicadores de cooldown/5xx."""
        for indicator in [
            "cooldown",
            "upstream stalled",
            "502",
            "503",
            "504",
        ]:
            with self.subTest(indicator=indicator):
                self._mock_run(stderr=f"Error: {indicator}\n")
                res = mod.probe_e2e("omniroute", "modelo")
                self.assertEqual(res["status"], "cooldown", f"falló para: {indicator}")

    def test_probe_e2e_fallo_other_errors(self):
        """probe_e2e devuelve fallo para errores que no son rate_limit ni cooldown."""
        self._mock_run(stderr="Error: 401 unauthorized\n")
        res = mod.probe_e2e("openrouter", "model:free")
        self.assertEqual(res["status"], "fallo")


class TestRunDigestRetryReady(unittest.TestCase):
    """Tests offline para run_digest verificando emisión de MODEL_PROBES_RETRY_READY."""

    def setUp(self):
        self._orig_stdout = sys.stdout
        sys.stdout = io.StringIO()

    def tearDown(self):
        sys.stdout = self._orig_stdout

    def _mock_latest_logs(self, entries: Dict[Tuple[str, str], Dict[str, Any]]):
        mod.latest_probe_records = lambda: entries

    def _mock_cfg_empty(self):
        return {"provider": {}, "providers": {}, "disabled_providers": []}

    def test_run_digest_emits_retry_ready_rate_limit_1day(self):
        """run_digest emite MODEL_PROBES_RETRY_READY para rate_limit de >=1 día."""
        logs = {
            ("freellmapi", "auto"): {
                "status": "rate_limit",
                "error": "rate limit exceeded",
                "date": days_ago(2),  # 2 días
            },
        }
        self._mock_latest_logs(logs)
        cfg = self._mock_cfg_empty()

        rc = mod.run_digest(cfg, max_age_days=7.0)

        output = sys.stdout.getvalue()
        self.assertEqual(rc, 0)
        self.assertIn("MODEL_PROBES_RETRY_READY:", output)
        self.assertIn("freellmapi/auto", output)
        self.assertIn("rate_limit/cooldown/timeout", output)

    def test_run_digest_emits_retry_ready_cooldown_1day(self):
        """run_digest emite MODEL_PROBES_RETRY_READY para cooldown de >=1 día."""
        logs = {
            ("omniroute", "gratuito"): {
                "status": "cooldown",
                "error": "cooldown active",
                "date": days_ago(1.5),
            },
        }
        self._mock_latest_logs(logs)
        cfg = self._mock_cfg_empty()

        rc = mod.run_digest(cfg, max_age_days=7.0)

        output = sys.stdout.getvalue()
        self.assertIn("MODEL_PROBES_RETRY_READY:", output)
        self.assertIn("omniroute/gratuito", output)

    def test_run_digest_emits_retry_ready_timeout_1day(self):
        """run_digest emite MODEL_PROBES_RETRY_READY para timeout de >=1 día."""
        logs = {
            ("openrouter", "model:free"): {
                "status": "timeout",
                "error": "timeout 150s",
                "date": days_ago(3),
            },
        }
        self._mock_latest_logs(logs)
        cfg = self._mock_cfg_empty()

        rc = mod.run_digest(cfg, max_age_days=7.0)

        output = sys.stdout.getvalue()
        self.assertIn("MODEL_PROBES_RETRY_READY:", output)
        self.assertIn("openrouter/model:free", output)

    def test_run_digest_no_retry_ready_below_1day(self):
        """run_digest NO emite RETRY_READY si age < 1 día."""
        logs = {
            ("freellmapi", "auto"): {
                "status": "rate_limit",
                "error": "rate limit exceeded",
                "date": days_ago(0.5),  # 12 horas
            },
        }
        self._mock_latest_logs(logs)
        cfg = self._mock_cfg_empty()

        rc = mod.run_digest(cfg, max_age_days=7.0)

        output = sys.stdout.getvalue()
        self.assertNotIn("MODEL_PROBES_RETRY_READY:", output)

    def test_run_digest_no_retry_ready_for_tool_ok(self):
        """run_digest NO emite RETRY_READY para tool_ok (solo stale si > max_age)."""
        logs = {
            ("freellmapi", "auto"): {
                "status": "tool_ok",
                "error": None,
                "date": days_ago(10),
            },
        }
        self._mock_latest_logs(logs)
        cfg = self._mock_cfg_empty()

        rc = mod.run_digest(cfg, max_age_days=7.0)

        output = sys.stdout.getvalue()
        self.assertNotIn("MODEL_PROBES_RETRY_READY:", output)
        # Debe aparecer MODEL_PROBES_STALE para tool_ok caducado
        self.assertIn("MODEL_PROBES_STALE:", output)

    def test_run_digest_multiple_retry_ready(self):
        """run_digest lista múltiples modelos en RETRY_READY."""
        logs = {
            ("freellmapi", "auto"): {"status": "rate_limit", "error": "", "date": days_ago(2)},
            ("omniroute", "gratuito"): {"status": "cooldown", "error": "", "date": days_ago(5)},
            ("openrouter", "m:free"): {"status": "timeout", "error": "", "date": days_ago(1)},
        }
        self._mock_latest_logs(logs)
        cfg = self._mock_cfg_empty()

        rc = mod.run_digest(cfg, max_age_days=7.0)

        output = sys.stdout.getvalue()
        self.assertIn("MODEL_PROBES_RETRY_READY: 3", output)
        self.assertIn("freellmapi/auto", output)
        self.assertIn("omniroute/gratuito", output)
        self.assertIn("openrouter/m:free", output)


if __name__ == "__main__":
    unittest.main(verbosity=2)
