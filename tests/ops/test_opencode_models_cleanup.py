#!/usr/bin/env python3
"""Tests offline de opencode-models-cleanup.py (sin red ni OpenCode real).

Cubre: parseo jsonc, deteccion de gratuitos, clasificacion de proveedores,
TTL del apply-from-log y heuristica de reintentos transitorios.

Uso: python3 -m unittest tests.ops.test_opencode_models_cleanup -v
  o: python3 tests/ops/test_opencode_models_cleanup.py
"""
import importlib.util
import json
import sys
import tempfile
import time
import unittest
from pathlib import Path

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


if __name__ == "__main__":
    unittest.main(verbosity=2)
