#!/usr/bin/env python3
import argparse
import base64
import json
import os
import re
import sys
from pathlib import Path

import yaml

try:
    import requests
except ImportError:  # pragma: no cover
    requests = None

DEFAULT_INVENTORY = ".agents/config/model-inventory.yaml"
DEFAULT_DENYLIST = ".agents/config/model-denylist.yaml"


def read_jsonc(path):
    text = Path(path).read_text()
    lines, in_block = [], False
    for line in text.split("\n"):
        s = line
        if in_block:
            if "*/" in s:
                s = s[s.index("*/") + 2:]
                in_block = False
            else:
                continue
        if "/*" in s:
            if "*/" in s:
                s = s[: s.index("/*")] + s[s.index("*/") + 2:]
            else:
                s = s[: s.index("/*")]
                in_block = True
        if "//" in s and "http" not in s:
            s = s[: s.index("//")]
        lines.append(s)
    cleaned = re.sub(r",(\s*[}\]])", r"\1", "\n".join(lines))
    return json.loads(cleaned)


def load_config(path=None):
    config_path = path or os.path.expanduser("~/.config/opencode/opencode.jsonc")
    if not os.path.exists(config_path):
        print("Error: config file not found", file=sys.stderr)
        sys.exit(1)
    try:
        return read_jsonc(config_path)
    except Exception:
        print("Error: invalid config file", file=sys.stderr)
        sys.exit(1)


def provider_section(config, provider):
    for sec in ("provider", "providers"):
        pcfg = (config.get(sec) or {}).get(provider)
        if isinstance(pcfg, dict):
            return sec, pcfg
    return None, None


def _load_yaml(path):
    if not path or not os.path.exists(path):
        return None
    with open(path, "r") as f:
        return yaml.safe_load(f)


def _has_image_modality(model_id: str, model_data: dict) -> bool:
    """Check if model supports image modality.
    Uses modalities field if present, otherwise heuristic on the model leaf:
    'vision' substring or a 'vl'/'vlm'/'omni'/'multimodal' token (mirrors the
    heuristic in scripts/ops/opencode-models-cleanup.py::_extract_modalities).
    The committed inventory may lack 'modalities' entirely, so the heuristic
    must not rely on it alone.
    """
    mods = (model_data or {}).get("modalities") or []
    if any(isinstance(m, str) and m.lower() == "image" for m in mods):
        return True
    leaf = str(model_id).rsplit("/", 1)[-1].lower()
    if "vision" in leaf:
        return True
    tokens = [t for t in re.split(r"[^a-z0-9]+", leaf) if t]
    return any(t in {"vl", "vlm", "omni", "multimodal"} for t in tokens)


def select_candidates(model_arg=None, config=None, inventory=None, denylist=None,
                      inventory_path=None, denylist_path=None, args=None):
    """Return sorted list of eligible candidates.
    If model_arg is defined, returns [model_arg].
    Prioritizes concrete models with 'image' modality and probe.status == 'tool_ok'.
    verified_free_combos (from 'verified_free_combos' or 'audited_combos_ok' in denylist) go at the end.
    """
    # Compat: allow passing an argparse Namespace as any of the path slots.
    if args is not None:
        inventory_path = getattr(args, "inventory", None) or inventory_path
        denylist_path = getattr(args, "denylist", None) or denylist_path
        if model_arg is None:
            model_arg = getattr(args, "model", None)
    if inventory_path is None and hasattr(inventory, "inventory"):
        inventory_path = getattr(inventory, "inventory")
    if denylist_path is None and hasattr(denylist, "denylist"):
        denylist_path = getattr(denylist, "denylist")
    if isinstance(inventory, str) and inventory_path is None:
        inventory_path = inventory
    if isinstance(denylist, str) and denylist_path is None:
        denylist_path = denylist
    if model_arg:
        return [model_arg]

    inv = inventory if isinstance(inventory, dict) else _load_yaml(
        os.path.expanduser(inventory_path or DEFAULT_INVENTORY))
    den = denylist if denylist is not None and not isinstance(denylist, str) else _load_yaml(
        os.path.expanduser(denylist_path or DEFAULT_DENYLIST))

    excluded = set()
    if isinstance(den, dict):
        for e in den.get("excluded") or []:
            if isinstance(e, dict) and e.get("id"):
                excluded.add(str(e["id"]))
            elif isinstance(e, str):
                excluded.add(e)
    elif isinstance(den, list):
        for e in den:
            if isinstance(e, dict) and e.get("id"):
                excluded.add(str(e["id"]))
            elif isinstance(e, str):
                excluded.add(e)

    # Load verified_free_combos from denylist (supports both keys for compatibility)
    verified_free_combos = []
    if isinstance(den, dict):
        for key in ("verified_free_combos", "audited_combos_ok"):
            for e in den.get(key) or []:
                if isinstance(e, dict) and e.get("id"):
                    verified_free_combos.append(str(e["id"]))
                elif isinstance(e, str):
                    verified_free_combos.append(e)

    providers = {}
    if isinstance(inv, dict):
        providers = inv.get("providers") or {}
    elif isinstance(inv, list):
        providers = {"": {"models": inv}}

    tool_ok_vision, tool_ok_other, free_combos = [], [], []

    for prov, pdata in providers.items():
        models = (pdata or {}).get("models") or [] if isinstance(pdata, dict) else []
        for m in models:
            if not isinstance(m, dict):
                continue
            mid = m.get("id") or m.get("name")
            if not mid:
                continue
            full = f"{prov}/{mid}" if prov else str(mid)
            if full in excluded or str(mid) in excluded:
                continue
            has_image = _has_image_modality(full, m)
            probe = m.get("probe") or {}
            status = probe.get("status") if isinstance(probe, dict) else None
            if has_image and status == "tool_ok":
                tool_ok_vision.append(full)
            elif has_image:
                tool_ok_other.append(full)
            # Track verified_free_combos separately (added at end)
            if str(mid) in verified_free_combos or full in verified_free_combos:
                free_combos.append(full)

    # Also add any verified_free_combos not already in providers (e.g., omniroute/blog).
    # An excluded combo must never re-enter as a fallback.
    for fc in verified_free_combos:
        if fc not in free_combos and fc not in excluded:
            free_combos.append(fc)

    # Return: vision tool_ok first, other image tool_ok, then free_combos at end
    # Deduplicate while preserving order (a verified_free_combo may also be
    # a tool_ok vision model already listed earlier)
    seen = set()
    result = []
    for cand in tool_ok_vision + tool_ok_other + free_combos:
        if cand not in seen:
            seen.add(cand)
            result.append(cand)
    return result


def select_model(model_arg=None, config=None, inventory=None, denylist=None,
                 inventory_path=None, denylist_path=None, args=None):
    """Compatibility shim: first element of select_candidates() (or the
    historical 'omniroute/blog' fallback when no candidate is eligible)."""
    candidates = select_candidates(model_arg=model_arg, config=config,
                                   inventory=inventory, denylist=denylist,
                                   inventory_path=inventory_path,
                                   denylist_path=denylist_path, args=args)
    return candidates[0] if candidates else "omniroute/blog"


def _resolve_env(value):
    if isinstance(value, str) and value.startswith("{env:") and value.endswith("}"):
        return os.environ.get(value[5:-1], "")
    return value


def resolve_provider_credentials(config, model):
    """(section, baseURL, apiKey) sin exponer secretos; fallback a raíz."""
    prov = model.split("/", 1)[0] if model and "/" in model else None
    sec, pcfg = (None, None)
    if prov:
        sec, pcfg = provider_section(config, prov)
    opts = (pcfg or {}).get("options") or {} if isinstance(pcfg, dict) else {}
    base_url = opts.get("baseURL") or config.get("baseURL") or ""
    api_key = _resolve_env(opts.get("apiKey") or config.get("apiKey") or "")
    if not base_url or not api_key:
        # Fallback local (sin imprimir): auth.json de OpenCode para proveedores
        # declarados en `providers` sin options (openrouter/opencode/...).
        fb_base, fb_key = _auth_json_credentials(prov)
        base_url = base_url or fb_base
        api_key = api_key or fb_key
    return sec, base_url, api_key


def _auth_json_credentials(provider):
    """(baseURL, apiKey) desde ~/.local/share/opencode/auth.json; ('','') si no aplica."""
    if not provider:
        return "", ""
    known = {"openrouter": "https://openrouter.ai/api/v1"}
    if provider not in known:
        return "", ""
    try:
        path = Path.home() / ".local" / "share" / "opencode" / "auth.json"
        data = json.loads(path.read_text())
        key = (data.get(provider) or {}).get("key") or ""
    except Exception:
        return "", ""
    return (known[provider], key) if key else ("", "")


def encode_image(image_path):
    with open(image_path, "rb") as f:
        b64 = base64.b64encode(f.read()).decode("utf-8")
    return f"data:image/png;base64,{b64}"


def build_payload(model_id, prompt, img_data):
    return {
        "model": model_id,
        "messages": [{"role": "user", "content": [
            {"type": "text", "text": prompt},
            {"type": "image_url", "image_url": {"url": img_data}},
        ]}],
        "max_tokens": 512,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description="Vision describe")
    parser.add_argument("--image", required=True, help="Path to PNG image")
    parser.add_argument("--prompt", default="Describe esta captura UI e identifica problemas visuales, solapamientos, contraste o layout.")
    parser.add_argument("--model", help="Model provider/model to use")
    parser.add_argument("--inventory", default=DEFAULT_INVENTORY, help="Path to model inventory yaml")
    parser.add_argument("--denylist", default=DEFAULT_DENYLIST, help="Path to model denylist yaml")
    parser.add_argument("--json", action="store_true", help="Output JSON")
    args = parser.parse_args(argv)

    config = load_config()
    try:
        img_data = encode_image(args.image)
    except Exception:
        print("Error reading image", file=sys.stderr)
        sys.exit(1)

    # Determinar candidatos: si --model se especificó, probar solo ese; si no, rotar
    if args.model:
        # User explicitly specified --model, test only that model (not the auto-selected one)
        candidates = [args.model]
    else:
        # Auto-select: iterate candidates up to 5 until success
        candidates = select_candidates(model_arg=None, config=config,
                                       inventory_path=args.inventory,
                                       denylist_path=args.denylist)

    for candidate in candidates[:5]:
        test_model = candidate
        test_sec, test_base_url, test_api_key = resolve_provider_credentials(config, test_model)
        if not test_base_url or not test_api_key:
            continue
        test_api_model = test_model.split("/", 1)[1] if test_sec and "/" in test_model else test_model
        test_payload = build_payload(test_api_model, args.prompt, img_data)
        try:
            response = requests.post(
                f"{test_base_url.rstrip('/')}/chat/completions",
                json=test_payload,
                headers={"Authorization": f"Bearer {test_api_key}", "Content-Type": "application/json"},
                timeout=30,
            )
            response.raise_for_status()
            result = response.json()
            desc = ""
            try:
                _msg = result["choices"][0]["message"]
                desc = _msg.get("content") or ""
                if isinstance(desc, list):
                    desc = "".join(p.get("text", "") for p in desc if isinstance(p, dict))
                if not desc and _msg.get("reasoning"):
                    desc = str(_msg.get("reasoning"))
            except Exception:
                desc = ""
            if desc:
                # Success! Output result
                if args.json:
                    print(json.dumps({"status": "OK", "model": test_model, "description": desc}))
                else:
                    print(desc)
                return
            # Empty description: rotate to the next candidate.
        except Exception:
            # HTTP error / transport failure: rotate to the next candidate.
            continue

    # All candidates failed
    print("Error calling vision service", file=sys.stderr)
    sys.exit(1)


if __name__ == "__main__":
    main()