#!/usr/bin/env python3
"""
Runner unificado de tests Python para CI.

Descubre y ejecuta todos los tests en tests/ y tests/ops/.
Exige que el total de tests ejecutados (result.testsRun) sea > 0.
Sale con código != 0 si algún test falla o si no se ejecuta ninguno.
"""

import sys
import subprocess
import importlib.util
import unittest
from pathlib import Path


def discover_test_modules(base_dirs):
    """Devuelve lista de rutas a módulos de test (test_*.py), sin duplicados."""
    test_files = []
    seen = set()
    for base in base_dirs:
        base_path = Path(base)
        if base_path.exists():
            for f in base_path.rglob("test_*.py"):
                # Evitar __pycache__; tests/ops/ cuelga de tests/, deduplicar por ruta resuelta
                if "__pycache__" not in f.parts and f.resolve() not in seen:
                    seen.add(f.resolve())
                    test_files.append(f)
    return sorted(test_files)


def load_module_from_path(filepath):
    """Carga un módulo Python desde su ruta absoluta."""
    module_name = f"test_module_{filepath.stem}"
    spec = importlib.util.spec_from_file_location(module_name, str(filepath))
    if spec is None or spec.loader is None:
        raise ImportError(f"No se pudo crear spec para {filepath}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[module_name] = module
    spec.loader.exec_module(module)
    return module


def main():
    # Directorios donde buscar tests Python
    base_dirs = ["tests", "tests/ops"]

    test_files = discover_test_modules(base_dirs)
    if not test_files:
        print("::error:: No se encontraron archivos de test (test_*.py) en tests/ ni tests/ops/")
        return 1

    print(f"Descubiertos {len(test_files)} archivos de test:")
    for f in test_files:
        print(f"  - {f}")

    # Construir suite combinada
    combined_suite = unittest.TestSuite()
    script_suites = []
    for tf in test_files:
        try:
            module = load_module_from_path(tf)
            module_suite = unittest.TestLoader().loadTestsFromModule(module)
            count = module_suite.countTestCases()
            if count > 0:
                combined_suite.addTest(module_suite)
                print(f"  ✓ {tf}: {count} test(s)")
            else:
                # Suite estilo script (sin TestCase): no omitir, se ejecuta como subproceso.
                script_suites.append(tf)
                print(f"  ✓ {tf}: 0 tests unittest (suite script, ejecución por subproceso)")
        except Exception as e:
            print(f"::error:: Error cargando {tf}: {e}")
            return 1

    total_tests = combined_suite.countTestCases()
    print(f"\nTotal de tests unittest a ejecutar: {total_tests} (+{len(script_suites)} suites script)")

    if total_tests == 0 and not script_suites:
        print("::error:: No se descubrieron tests ejecutables (total = 0)")
        return 1

    # Suites script: ejecución real por subproceso; exit != 0 tumba el runner.
    script_failures = 0
    for tf in script_suites:
        print(f"== RUN python3 {tf} (suite script)")
        try:
            rc = subprocess.run([sys.executable, str(tf)], timeout=600).returncode
        except subprocess.TimeoutExpired:
            print(f"::error:: Timeout ejecutando suite script {tf}")
            script_failures += 1
            continue
        if rc != 0:
            print(f"::error:: FAIL suite script {tf} (exit {rc})")
            script_failures += 1
        else:
            print(f"PASS {tf}")

    # Ejecutar suites unittest
    tests_run = 0
    if total_tests > 0:
        runner = unittest.TextTestRunner(verbosity=2, stream=sys.stdout)
        result = runner.run(combined_suite)
        tests_run = result.testsRun
        if result.failures or result.errors:
            print(f"::error:: {len(result.failures)} fallo(s), {len(result.errors)} error(es)")
            return 1

    # Validar: ejecución real > 0 (unittest o suites script) y sin fallos
    if tests_run == 0 and not script_suites:
        print("::error:: runner reportó testsRun = 0 (falso PASS vacuo)")
        return 1

    if script_failures:
        print(f"::error:: {script_failures} suite(s) script con fallo")
        return 1

    print(f"\n✓ Todos los {tests_run} tests pasaron correctamente (+{len(script_suites)} suites script)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
