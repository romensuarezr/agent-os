#!/usr/bin/env python3
"""Tests deterministas de scripts/ops/model-benchmark.py (sin red ni modelos).

Sustituye `opencode run` por un runner falso en PATH (mismo brownie que la
infraestructura de probe) y verifica:
  1. --dry-run clasifica solo los tool_ok vigentes y no lanza nada.
  2. --check mide éxito/latencia por tipo sin escribir routing-policy.yaml.
  3. --apply escribe la tabla `benchmarks.task_types` con fecha conservando
     el resto de la política, y recomienda el tool_ok más rápido por tipo.
  4. Modelo no tool_ok en --models -> FAIL cerrado.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SCRIPT = ROOT / "scripts" / "ops" / "model-benchmark.py"
FAILS = []


def check(name, cond, extra=""):
    print(("  PASS " if cond else "  FAIL ") + name + (f" — {extra}" if extra and not cond else ""))
    if not cond:
        FAILS.append(name)


FAKE_RUNNER = r'''#!/usr/bin/env python3
import os, sys, time
args = sys.argv[1:]
model = args[args.index("-m") + 1] if "-m" in args else ""
prompt = args[-1] if args else ""
cwd = os.getcwd()
slow = "omniroute/fast-slow" in (model or "")
if slow:
    time.sleep(0.05)
if "fixture.md" in prompt:
    print(open(os.path.join(cwd, "fixture.md")).read())
elif "BENCHMARK-CODE-OK" in prompt:
    p = os.path.join(cwd, "fixture.py")
    s = open(p).read().replace("return a - b", "return a + b")
    open(p, "w").write(s)
    print("BENCHMARK-CODE-OK")
elif "BENCHMARK-REVIEW" in prompt:
    print("BENCHMARK-REVIEW-OK")
elif "module.py" in prompt:
    print(open(os.path.join(cwd, "module.py")).read())
else:
    print("sin accion", file=sys.stderr); sys.exit(3)
'''


def make_env(tmp: Path):
    bindir = tmp / "bin"
    bindir.mkdir()
    (bindir / "opencode").write_text(FAKE_RUNNER)
    os.chmod(bindir / "opencode", 0o755)
    env = dict(os.environ)
    env["PATH"] = f"{bindir}:{env['PATH']}"
    return env


def run(args, env, tmp):
    return subprocess.run(
        [sys.executable, str(SCRIPT), *args],
        cwd=str(tmp), env=env, capture_output=True, text=True, timeout=120)


def main():
    tmp = Path(tempfile.mkdtemp(prefix="bench-test-"))
    try:
        env = make_env(tmp)
        # inventario mínimo: 2 tool_ok + 1 fallo que no debe entrar
        inv_dir = tmp / ".agents" / "config"
        inv_dir.mkdir(parents=True)
        (inv_dir / "model-inventory.yaml").write_text(
            "generated_at: '2026-12-15T00:00:00'\n"
            "providers:\n"
            "  omniroute:\n"
            "    models:\n"
            "    - id: fast-one\n"
            "      probe: {status: tool_ok, date: '2026-12-15T00:00:00'}\n"
            "    - id: fast-slow\n"
            "      probe: {status: tool_ok, date: '2026-12-15T00:00:00'}\n"
            "    - id: bad-one\n"
            "      probe: {status: fallo, date: '2026-12-15T00:00:00'}\n",
            encoding="utf-8")
        # el script resuelve rutas relativas a ROOT (del propio script); para
        # aislar, se copia ROOT mínimo: symlink del árbol ops + config propia
        raise SystemExit(_run_with_root(tmp, env))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def _run_with_root(tmp: Path, env):
    # Copia mínima del repo: scripts/ops (script + cleanup) y config local.
    ops = tmp / "scripts" / "ops"
    ops.mkdir(parents=True)
    for name in ("model-benchmark.py", "opencode-models-cleanup.py"):
        shutil.copy(ROOT / "scripts" / "ops" / name, ops / name)
    cfg = tmp / ".agents" / "config"
    cfg.mkdir(parents=True, exist_ok=True)
    # routing mínimo válido
    (cfg / "routing-policy.yaml").write_text(
        'version: "1.0.0"\nupdated_at: "2026-01-01"\nendpoints: {}\n', encoding="utf-8")
    script = ops / "model-benchmark.py"
    def r(*a):
        return subprocess.run([sys.executable, str(script), *a],
                              cwd=str(tmp), env=env, capture_output=True, text=True, timeout=180)

    # 1) dry-run
    p = r("--dry-run", "--json")
    try:
        d = json.loads(p.stdout)
    except Exception:
        d = {}
    check("dry-run exit 0", p.returncode == 0, p.stderr[-300:])
    check("dry-run solo tool_ok (2)", d.get("models_tool_ok") == 2
          and "omniroute/bad-one" not in d.get("models", []), str(d)[:300])

    # 2) check no escribe
    before = (cfg / "routing-policy.yaml").read_text(encoding="utf-8")
    p = r("--check", "--json")
    def _json(out):
        i = out.find("{")
        try:
            return json.loads(out[i:])
        except Exception:
            return {}
    d = _json(p.stdout)
    check("check exit 0", p.returncode == 0, p.stderr[-300:])
    check("check 8 runs (2 modelos × 4 tipos)", d.get("runs") == 8, str(d.get("runs")))
    check("check no escribe routing", (cfg / "routing-policy.yaml").read_text(encoding="utf-8") == before)

    # 3) apply escribe tabla con fecha y conserva el resto
    p = r("--apply", "--json")
    d = _json(p.stdout)
    check("apply exit 0", p.returncode == 0, p.stderr[-300:])
    policy = (cfg / "routing-policy.yaml").read_text(encoding="utf-8")
    check("tabla escrita con benchmarks", "benchmarks:" in policy and "task_types:" in policy)
    check("fecha presente", "generated_at:" in policy)
    check("conserva endpoints/version", "version: 1.0.0" in policy and "endpoints:" in policy)
    tbl = (d.get("table") or {}).get("code") or {}
    check("code: recomendado el rápido", tbl.get("recommended") == "omniroute/fast-one", str(tbl)[:300])
    check("code: fallback declarado", tbl.get("fallback") == "omniroute/fast-slow", str(tbl)[:300])

    # 4) modelo no tool_ok -> FAIL cerrado
    p = r("--check", "--json", "--models", "omniroute/bad-one")
    d = _json(p.stdout)
    check("no tool_ok -> FAIL", p.returncode != 0 and d.get("status") == "FAIL", p.stdout[:200])

    print(f"\n{'✅ TODOS LOS TESTS PASARON' if not FAILS else '❌ FALLARON: ' + ', '.join(FAILS)}")
    return 1 if FAILS else 0


if __name__ == "__main__":
    main()
