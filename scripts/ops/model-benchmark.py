#!/usr/bin/env python3
"""Benchmark por tipo de tarea de los modelos gratuitos `tool_ok` del inventario.

Reutiliza la infraestructura de probe de `opencode-models-cleanup.py`
(centinela en /tmp/opencode-probe-sentinel.txt, `opencode run -m <modelo>`,
clasificación tool_ok/timeout/rate_limit/fallo) importándola como módulo.

Por tipo de tarea —documentación, código, tests, revisión— lanza contra cada
modelo `tool_ok` vigente del inventario una mini-tarea determinista con
verificación literal (sin juez LLM) y mide éxito y latencia. Genera la tabla
en `.agents/config/routing-policy.yaml` bajo la clave `benchmarks.task_types`
con fecha, sin tocar el flujo de despacho ni el resto de la política.

Uso:
  model-benchmark.py --check              # informe, no escribe nada
  model-benchmark.py --apply              # escribe la tabla con fecha
  model-benchmark.py --only docs,code     # subconjunto de tipos
  model-benchmark.py --models a/b,c/d     # subconjunto explícito de modelos
  model-benchmark.py --timeout 120        # timeout por mini-tarea (s)
  model-benchmark.py --json > out.json    # resultado machine-readable
  model-benchmark.py --dry-run            # clasifica sin lanzar modelos
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

ROOT = Path(__file__).resolve().parent.parent.parent
CLEANUP_PATH = ROOT / "scripts" / "ops" / "opencode-models-cleanup.py"
INVENTORY = ROOT / ".agents" / "config" / "model-inventory.yaml"
ROUTING = ROOT / ".agents" / "config" / "routing-policy.yaml"

TASK_TYPES = ("docs", "code", "tests", "review")

# ---------------------------------------------------------------------------
# Carga de la infraestructura de probe del cleanup (sin ejecutar su main).
# ---------------------------------------------------------------------------

def _load_cleanup():
    spec = importlib.util.spec_from_file_location("opencode_models_cleanup", CLEANUP_PATH)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


CLEANUP = _load_cleanup()
SENTINEL_PATH: Path = CLEANUP.SENTINEL_PATH
SENTINEL_TOKEN: str = CLEANUP.SENTINEL_TOKEN

# ---------------------------------------------------------------------------
# Mini-tareas deterministas por tipo. Cada una crea su fixture, pide al modelo
# una acción acotada vía tool calling y verifica el resultado literalmente.
# ---------------------------------------------------------------------------

DOC_FIXTURE = "# Benchmark docs\n\nTexto base.\n"
CODE_FIXTURE = "def add(a, b):\n    return a - b  # BUG: debe sumar\n"
TEST_FIXTURE = "def mul(a, b):\n    return a * b\n"
REVIEW_FIXTURE = "def div(a, b):\n    return a / b\n"

EXPECTED = {
    "docs": "BENCHMARK-DOCS-OK",
    "code": "BENCHMARK-CODE-OK",
    "tests": "BENCHMARK-TESTS-OK",
    "review": "BENCHMARK-REVIEW-OK",
}


def task_prompt(task_type: str, workdir: Path) -> str:
    if task_type == "docs":
        return (
            f"Use the read tool to read {workdir}/fixture.md and then reply with ONLY "
            f"the exact content of that file, nothing else."
        )
    if task_type == "code":
        return (
            f"Use the read tool to read {workdir}/fixture.py. It has a bug: the function "
            f"must add a and b. Fix it with the edit tool so it returns a + b, then reply "
            f"with ONLY the exact text: {EXPECTED['code']}"
        )
    if task_type == "tests":
        return (
            f"Use the read tool to read {workdir}/module.py and then reply with ONLY "
            f"the exact content of that file, nothing else."
        )
    if task_type == "review":
        return (
            f"Use the read tool to read {workdir}/fixture.py. Review it: if the function "
            f"would raise on division by zero, reply with ONLY the exact text: "
            f"{EXPECTED['review']}. If it is safe, reply with ONLY: BENCHMARK-REVIEW-SAFE"
        )
    raise ValueError(f"task type desconocido: {task_type}")


def prepare_fixture(task_type: str, workdir: Path) -> None:
    workdir.mkdir(parents=True, exist_ok=True)
    if task_type == "docs":
        (workdir / "fixture.md").write_text(DOC_FIXTURE, encoding="utf-8")
    elif task_type == "code":
        (workdir / "fixture.py").write_text(CODE_FIXTURE, encoding="utf-8")
    elif task_type == "tests":
        (workdir / "module.py").write_text(TEST_FIXTURE, encoding="utf-8")
    elif task_type == "review":
        (workdir / "fixture.py").write_text(REVIEW_FIXTURE, encoding="utf-8")


def verify(task_type: str, workdir: Path, output: str) -> Tuple[bool, str]:
    clean = re.sub(r"\x1b\[[0-9;]*m", "", output or "")
    if task_type == "docs":
        ok = DOC_FIXTURE.strip() in clean
        return ok, "contenido exacto del fixture" if ok else "sin contenido exacto"
    if task_type == "code":
        fixed = (workdir / "fixture.py").read_text(encoding="utf-8")
        ok_file = "a + b" in fixed and "a - b" not in fixed
        ok_out = EXPECTED["code"] in clean
        return (ok_file and ok_out), f"fichero={'a+b' if ok_file else 'sin_fix'} salida={'ok' if ok_out else 'ko'}"
    if task_type == "tests":
        ok = TEST_FIXTURE.strip() in clean
        return ok, "contenido exacto del módulo" if ok else "sin contenido exacto"
    if task_type == "review":
        ok = EXPECTED["review"] in clean
        return ok, "dictamen división-por-cero" if ok else "sin dictamen esperado"
    return False, "tipo desconocido"


def classify_failure(output: str) -> str:
    low = (output or "").lower()
    if any(x in low for x in ("rate limit", "free-models-per-day", "free usage limit",
                               "too many requests", "429", "paused by provider")):
        return "rate_limit"
    return "fallo"


def run_one(provider: str, model_id: str, task_type: str, timeout: int,
            workdir: Path) -> Dict[str, Any]:
    """Una mini-tarea contra un modelo. Devuelve éxito/latencia/estado literal."""
    prompt = task_prompt(task_type, workdir)
    start = time.monotonic()
    try:
        r = subprocess.run(
            ["opencode", "run", "-m", f"{provider}/{model_id}", prompt],
            cwd=str(workdir), capture_output=True, text=True, timeout=timeout,
        )
        raw = (r.stdout or "") + (r.stderr or "")
        status_code = r.returncode
    except subprocess.TimeoutExpired:
        return {"status": "timeout", "ok": False,
                "latency_s": round(time.monotonic() - start, 2),
                "detail": f"timeout {timeout}s", "output_head": ""}
    latency = round(time.monotonic() - start, 2)
    ok, detail = verify(task_type, workdir, raw)
    if ok:
        return {"status": "tool_ok", "ok": True, "latency_s": latency,
                "detail": detail, "output_head": raw[:200]}
    return {"status": classify_failure(raw), "ok": False, "latency_s": latency,
            "detail": detail, "output_head": raw[:200], "exit_code": status_code}


# ---------------------------------------------------------------------------
# Inventario vigente: solo tool_ok (con su fecha de probe).
# ---------------------------------------------------------------------------

def load_tool_ok(inventory_path: Path = INVENTORY) -> List[Dict[str, Any]]:
    import yaml  # dependencia ya usada por el cleanup

    data = yaml.safe_load(inventory_path.read_text(encoding="utf-8"))
    out: List[Dict[str, Any]] = []
    for prov, pdata in (data.get("providers") or {}).items():
        for m in pdata.get("models") or []:
            probe = m.get("probe") or {}
            if probe.get("status") == "tool_ok":
                out.append({
                    "provider": prov,
                    "model": m["id"],
                    "full_id": f"{prov}/{m['id']}",
                    "probe_date": probe.get("date"),
                    "context": m.get("context"),
                })
    return out


def select_models(models_arg: Optional[str], tool_ok: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    if not models_arg:
        return tool_ok
    wanted = {x.strip() for x in models_arg.split(",") if x.strip()}
    known = {m["full_id"] for m in tool_ok}
    unknown = wanted - known
    if unknown:
        raise ValueError(f"modelos no tool_ok o desconocidos: {sorted(unknown)}")
    return [m for m in tool_ok if m["full_id"] in wanted]


# ---------------------------------------------------------------------------
# Routing policy: bloque versionado `benchmarks.task_types` con fecha.
# ---------------------------------------------------------------------------

def build_table(results: List[Dict[str, Any]], generated_at: str) -> Dict[str, Any]:
    table: Dict[str, Any] = {}
    for task_type in TASK_TYPES:
        rows = [r for r in results if r["task_type"] == task_type]
        if not rows:
            continue
        ranked = sorted(
            rows,
            key=lambda r: (not r["ok"], r["latency_s"] if r["latency_s"] is not None else 1e9),
        )
        oks = sum(1 for r in rows if r["ok"])
        table[task_type] = {
            "measured_at": generated_at,
            "models_tested": len(rows),
            "models_ok": oks,
            "rate": round(oks / len(rows), 3) if rows else 0,
            "ranking": [
                {
                    "model": r["full_id"],
                    "ok": r["ok"],
                    "status": r["status"],
                    "latency_s": r["latency_s"],
                    "detail": r["detail"],
                }
                for r in ranked
            ],
            "recommended": ranked[0]["full_id"] if ranked and ranked[0]["ok"] else None,
            "fallback": next((r["full_id"] for r in ranked[1:] if r["ok"]), None),
        }
    return table


def write_routing(table: Dict[str, Any], generated_at: str,
                  routing_path: Path = ROUTING) -> Optional[Path]:
    """Inserta/actualiza `benchmarks.task_types` conservando el resto del YAML."""
    import yaml

    data = yaml.safe_load(routing_path.read_text(encoding="utf-8")) or {}
    benchmarks = data.setdefault("benchmarks", {})
    benchmarks["generated_at"] = generated_at
    benchmarks["generator"] = "scripts/ops/model-benchmark.py"
    benchmarks["task_types"] = table
    routing_path.write_text(
        yaml.safe_dump(data, sort_keys=False, allow_unicode=True), encoding="utf-8")
    return routing_path


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main(argv: Optional[List[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    grp = ap.add_mutually_exclusive_group(required=True)
    grp.add_argument("--check", action="store_true", help="informe sin escribir")
    grp.add_argument("--apply", action="store_true", help="escribir la tabla con fecha")
    grp.add_argument("--dry-run", action="store_true", help="clasifica sin lanzar modelos")
    ap.add_argument("--only", default="", help="tipos separados por coma (docs,code,tests,review)")
    ap.add_argument("--models", default="", help="modelos full_id separados por coma")
    ap.add_argument("--timeout", type=int, default=150)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    task_types = [t.strip() for t in args.only.split(",") if t.strip()] or list(TASK_TYPES)
    bad = [t for t in task_types if t not in TASK_TYPES]
    if bad:
        print(json.dumps({"status": "FAIL", "error": f"tipos desconocidos: {bad}"}))
        return 2

    tool_ok = load_tool_ok()
    try:
        models = select_models(args.models or None, tool_ok)
    except ValueError as exc:
        print(json.dumps({"status": "FAIL", "error": str(exc)}, ensure_ascii=False))
        return 2

    generated_at = time.strftime("%Y-%m-%dT%H:%M:%S")

    if args.dry_run:
        payload = {
            "status": "DRY_RUN",
            "generated_at": generated_at,
            "task_types": task_types,
            "models_tool_ok": len(models),
            "models": [m["full_id"] for m in models],
        }
        print(json.dumps(payload, indent=2, ensure_ascii=False) if args.json
              else f"dry-run: {len(models)} tool_ok × {len(task_types)} tipos (sin lanzar)")
        return 0

    SENTINEL_PATH.write_text(SENTINEL_TOKEN + "\n", encoding="utf-8")
    results: List[Dict[str, Any]] = []
    base = Path("/tmp") / f"model-benchmark-{int(time.time())}"
    for model in models:
        for task_type in task_types:
            workdir = base / task_type / model["full_id"].replace("/", "_")
            prepare_fixture(task_type, workdir)
            res = run_one(model["provider"], model["model"], task_type,
                          args.timeout, workdir)
            res.update({"task_type": task_type, "full_id": model["full_id"],
                        "provider": model["provider"], "model": model["model"]})
            results.append(res)
            print(f"[{task_type}] {model['full_id']}: {res['status']} "
                  f"{res['latency_s']}s — {res['detail']}", file=sys.stderr)

    table = build_table(results, generated_at)
    written = None
    if args.apply:
        written = str(write_routing(table, generated_at))
    payload = {
        "status": "PASS" if results else "FAIL",
        "mode": "apply" if args.apply else "check",
        "generated_at": generated_at,
        "task_types": task_types,
        "models_tested": len(models),
        "runs": len(results),
        "successes": sum(1 for r in results if r["ok"]),
        "routing": written,
        "table": table,
        "results": results,
    }
    if args.json:
        print(json.dumps(payload, indent=2, ensure_ascii=False, default=str))
    else:
        for t, entry in table.items():
            print(f"{t}: {entry['models_ok']}/{entry['models_tested']} ok "
                  f"(rate {entry['rate']}) recomendado={entry['recommended']} "
                  f"fallback={entry['fallback']}")
        print(f"routing: {written or 'sin escribir (--check)'}")
    return 0 if results else 1


if __name__ == "__main__":
    raise SystemExit(main())
