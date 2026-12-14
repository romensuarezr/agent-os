#!/usr/bin/env python3
import base64
import io
import json
import os
import shutil
import sys
import tempfile
import unittest
from unittest import mock
import importlib.util
from pathlib import Path

import yaml

spec = importlib.util.spec_from_file_location(
    "vision_describe",
    Path(__file__).resolve().parents[2] / "scripts/ops/vision-describe.py",
)
vision_describe = importlib.util.module_from_spec(spec)
sys.modules["vision_describe"] = vision_describe
spec.loader.exec_module(vision_describe)


class TestVisionDescribe(unittest.TestCase):
    def setUp(self):
        self.temp_dir = tempfile.mkdtemp()
        self.original_cwd = os.getcwd()
        self._env_patch = mock.patch.dict(os.environ, {"HOME": self.temp_dir, "TEST_VISION_KEY": "env-secret-123"})
        self._env_patch.start()
        self.addCleanup(self._env_patch.stop)
        os.makedirs(os.path.join(self.temp_dir, ".config", "opencode"), exist_ok=True)
        os.makedirs(os.path.join(self.temp_dir, ".agents", "config"), exist_ok=True)
        os.chdir(self.temp_dir)
        self.mock_config = {
            "provider": {
                "freellmapi": {
                    "options": {
                        "baseURL": "https://api.example.com/v1/",
                        "apiKey": "{env:TEST_VISION_KEY}",
                    }
                }
            }
        }
        self.config_path = os.path.join(self.temp_dir, ".config", "opencode", "opencode.jsonc")
        self._write_config(self.mock_config)
        inventory = {
            "providers": {
                "freellmapi": {"models": [
                    {"id": "text-only", "modalities": ["text"], "probe": {"status": "tool_ok"}},
                    {"id": "blocked-vision", "modalities": ["text", "image"], "probe": {"status": "tool_ok"}},
                    {"id": "slow-vision", "modalities": ["text", "image"], "probe": {"status": "timeout"}},
                    {"id": "auto:vision", "modalities": ["text", "image"], "probe": {"status": "tool_ok"}},
                ]}
            }
        }
        self.inventory_path = os.path.join(self.temp_dir, ".agents", "config", "model-inventory.yaml")
        with open(self.inventory_path, "w") as f:
            yaml.dump(inventory, f)
        denylist = {"excluded": [{"id": "freellmapi/blocked-vision"}]}
        self.denylist_path = os.path.join(self.temp_dir, ".agents", "config", "model-denylist.yaml")
        with open(self.denylist_path, "w") as f:
            yaml.dump(denylist, f)

    def tearDown(self):
        os.chdir(self.original_cwd)
        shutil.rmtree(self.temp_dir, ignore_errors=True)

    def _write_config(self, cfg):
        os.makedirs(os.path.dirname(self.config_path), exist_ok=True)
        with open(self.config_path, "w") as f:
            json.dump(cfg, f)

    def _fake_expanduser(self, p):
        if isinstance(p, str) and p.startswith("~"):
            return self.temp_dir + p[1:]
        if isinstance(p, str) and p.startswith(".agents"):
            return os.path.join(self.temp_dir, p)
        return p

    def test_select_model_inventory_denylist_tool_ok_priority(self):
        with mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser):
            result = vision_describe.select_model(None, self.mock_config, inventory_path=self.inventory_path, denylist_path=self.denylist_path)
        self.assertEqual(result, "freellmapi/auto:vision")

    def test_select_model_explicit_arg(self):
        self.assertEqual(vision_describe.select_model("omniroute/blog", self.mock_config), "omniroute/blog")

    def test_select_model_denylist_simple_list(self):
        inv = {"providers": {"prov": {"models": [{"id": "m1", "modalities": ["image"], "probe": {"status": "tool_ok"}}]}}}
        with mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser):
            result = vision_describe.select_model(None, {}, inventory=inv, denylist=[{"id": "prov/m1"}, {"id": "prov/other"}])
        self.assertEqual(result, "omniroute/blog")

    def test_resolve_provider_and_providers_env(self):
        sec, base, key = vision_describe.resolve_provider_credentials(self.mock_config, "freellmapi/auto:vision")
        self.assertEqual((sec, base, key), ("provider", "https://api.example.com/v1/", "env-secret-123"))
        cfg2 = {"providers": {"prov": {"options": {"baseURL": "https://x.test/v1", "apiKey": "{env:TEST_VISION_KEY}"}}}}
        sec2, base2, key2 = vision_describe.resolve_provider_credentials(cfg2, "prov/model")
        self.assertEqual((sec2, base2, key2), ("providers", "https://x.test/v1", "env-secret-123"))

    def test_resolve_root_fallback_mock(self):
        cfg = {"baseURL": "https://root.example/v1", "apiKey": "root-key"}
        sec, base, key = vision_describe.resolve_provider_credentials(cfg, "omniroute/blog")
        self.assertIsNone(sec)
        self.assertEqual((base, key), ("https://root.example/v1", "root-key"))

    def test_read_jsonc_comments_and_trailing_commas(self):
        lines = [
            "{",
            "  // comment line",
            "  /* block */ \"provider\": {\"p\": {\"options\": {\"baseURL\": \"https://x.test/v1\",}}},",
            "}",
        ]
        with open(self.config_path, "w") as f:
            f.write("\n".join(lines))
        cfg = vision_describe.read_jsonc(self.config_path)
        self.assertEqual(cfg["provider"]["p"]["options"]["baseURL"], "https://x.test/v1")

    def test_encode_image_success(self):
        with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tmp:
            tmp.write(b"\x89PNG\r\n\x1a\nhello")
            tmp_path = tmp.name
        try:
            encoded = vision_describe.encode_image(tmp_path)
            self.assertTrue(encoded.startswith("data:image/png;base64,"))
            base64.b64decode(encoded.split(",", 1)[1])
        finally:
            os.unlink(tmp_path)

    def _mock_response(self):
        r = mock.Mock()
        r.raise_for_status = lambda: None
        r.json = lambda: {"choices": [{"message": {"content": "Test description"}}]}
        return r

    def test_payload_multimodal_and_no_secret_leak(self):
        img = os.path.join(self.temp_dir, "shot.png")
        with open(img, "wb") as f:
            f.write(b"PNGDATA")
        argv = ["--image", img, "--json", "--inventory", self.inventory_path, "--denylist", self.denylist_path]
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(sys, "argv", ["vision-describe.py"] + argv), \
             mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser), \
             mock.patch("requests.post") as mp, \
             mock.patch.object(sys, "stdout", out), mock.patch.object(sys, "stderr", err):
            mp.return_value = self._mock_response()
            vision_describe.main()
        stdout, stderr = out.getvalue(), err.getvalue()
        self.assertNotIn("env-secret-123", stdout)
        self.assertNotIn("env-secret-123", stderr)
        self.assertNotIn("api.example.com", stdout)
        self.assertNotIn("api.example.com", stderr)
        parsed = json.loads(stdout)
        self.assertEqual(parsed["status"], "OK")
        self.assertEqual(parsed["model"], "freellmapi/auto:vision")
        self.assertEqual(parsed["description"], "Test description")
        args, kwargs = mp.call_args
        self.assertEqual(args[0], "https://api.example.com/v1/chat/completions")
        self.assertEqual(kwargs["headers"]["Authorization"], "Bearer env-secret-123")
        payload = kwargs["json"]
        self.assertEqual(payload["model"], "auto:vision")
        self.assertEqual(payload["max_tokens"], 512)
        self.assertNotIn("timeout", payload)
        content = payload["messages"][0]["content"]
        self.assertEqual(content[0]["type"], "text")
        self.assertEqual(content[1]["type"], "image_url")
        self.assertTrue(content[1]["image_url"]["url"].startswith("data:image/png;base64,"))

    def test_main_missing_image_exits_1(self):
        argv = ["--image", os.path.join(self.temp_dir, "nope.png"), "--json"]
        err = io.StringIO()
        with mock.patch.object(sys, "argv", ["x"] + argv), \
             mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser), \
             mock.patch.object(sys, "stderr", err):
            with self.assertRaises(SystemExit) as cm:
                vision_describe.main()
        self.assertEqual(cm.exception.code, 1)
        self.assertNotIn("env-secret-123", err.getvalue())

    def test_main_missing_config_exits_1(self):
        shutil.rmtree(os.path.join(self.temp_dir, ".config", "opencode"))
        err = io.StringIO()
        with mock.patch.object(sys, "argv", ["x", "--image", "a.png"]), \
             mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser), \
             mock.patch.object(sys, "stderr", err):
            with self.assertRaises(SystemExit) as cm:
                vision_describe.main()
        self.assertEqual(cm.exception.code, 1)

    def test_main_missing_api_key_exits_1(self):
        self._write_config({"provider": {"freellmapi": {"options": {"baseURL": "https://api.example.com/v1"}}}})
        img = os.path.join(self.temp_dir, "shot.png")
        Path(img).write_bytes(b"x")
        err = io.StringIO()
        with mock.patch.object(sys, "argv", ["x", "--image", img, "--model", "freellmapi/auto:vision"]), \
             mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser), \
             mock.patch.object(sys, "stderr", err):
            with self.assertRaises(SystemExit) as cm:
                vision_describe.main()
        self.assertEqual(cm.exception.code, 1)
        self.assertNotIn("api.example.com", err.getvalue())

    def test_select_candidates_prioritizes_concrete_over_free_combos(self):
        """Test a) select_candidates prioritizes concrete tool_ok vision models
        over verified_free_combos like omniroute/blog."""
        inv = {"providers": {"omniroute": {"models": [
            {"id": "blog", "modalities": ["text"], "probe": {"status": "tool_ok"}},
            {"id": "calidad", "modalities": ["text"], "probe": {"status": "tool_ok"}},
            {"id": "gratuito", "modalities": ["text"], "probe": {"status": "tool_ok"}},
        ]}, "freellmapi": {"models": [
            {"id": "auto:vision", "modalities": ["text", "image"], "probe": {"status": "tool_ok"}},
            {"id": "gemini-vision", "modalities": ["text", "image"], "probe": {"status": "tool_ok"}},
        ]}}}
        den = {"excluded": [], "verified_free_combos": [
            "omniroute/blog", "omniroute/calidad", "omniroute/gratuito"
        ]}
        with mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser):
            candidates = vision_describe.select_candidates(
                None, {}, inventory=inv, denylist=den)
        # Concrete vision models with tool_ok should come first
        self.assertIn("freellmapi/auto:vision", candidates)
        self.assertLess(
            candidates.index("freellmapi/auto:vision"),
            candidates.index("omniroute/blog"))
        self.assertLess(
            candidates.index("freellmapi/auto:vision"),
            candidates.index("omniroute/calidad"))
        self.assertLess(
            candidates.index("freellmapi/auto:vision"),
            candidates.index("omniroute/gratuito"))
        # Free combos should be at the end
        self.assertEqual(candidates[-3:], ["omniroute/blog", "omniroute/calidad", "omniroute/gratuito"])

    def test_main_rotates_to_next_candidate_on_failure(self):
        """Test b) when first candidate fails (HTTP 500) without --model,
        main() rotates to second candidate and returns status OK."""
        # Create inventory with two vision candidates
        inv = {"providers": {"freellmapi": {"models": [
            {"id": "first-vision", "modalities": ["text", "image"], "probe": {"status": "tool_ok"}},
            {"id": "second-vision", "modalities": ["text", "image"], "probe": {"status": "tool_ok"}},
        ]}}}
        inv_path = os.path.join(self.temp_dir, ".agents", "config", "rot-test-inventory.yaml")
        with open(inv_path, "w") as f:
            yaml.dump(inv, f)
        den_path = os.path.join(self.temp_dir, ".agents", "config", "rot-test-denylist.yaml")
        with open(den_path, "w") as f:
            yaml.dump({"excluded": []}, f)
        img = os.path.join(self.temp_dir, "shot.png")
        with open(img, "wb") as f:
            f.write(b"PNGDATA")
        argv = ["--image", img, "--json", "--inventory", inv_path, "--denylist", den_path]
        out, err = io.StringIO(), io.StringIO()

        def side_effect(*args, **kwargs):
            # First call: raise HTTPError (simulate 500)
            if side_effect.call_count == 1:
                raise Exception("HTTP 500 Internal Server Error")
            # Second call: success
            r = mock.Mock()
            r.raise_for_status = lambda: None
            r.json = lambda: {"choices": [{"message": {"content": "Second model works"}}]}
            return r
        side_effect.call_count = 0
        def counted_side_effect(*args, **kwargs):
            side_effect.call_count += 1
            return side_effect(*args, **kwargs)

        with mock.patch.object(sys, "argv", ["vision-describe.py"] + argv), \
             mock.patch.object(os.path, "expanduser", side_effect=self._fake_expanduser), \
             mock.patch("requests.post", side_effect=counted_side_effect), \
             mock.patch.object(sys, "stdout", out), mock.patch.object(sys, "stderr", err):
            vision_describe.main()
        stdout, stderr = out.getvalue(), err.getvalue()
        self.assertEqual(stderr, "")
        parsed = json.loads(stdout)
        self.assertEqual(parsed["status"], "OK")
        self.assertEqual(parsed["model"], "freellmapi/second-vision")
        self.assertEqual(parsed["description"], "Second model works")


if __name__ == "__main__":
    unittest.main()
