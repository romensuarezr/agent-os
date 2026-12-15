#!/usr/bin/env python3
"""
Runner unificado de tests Python para CI.

Descubre y ejecuta todos los tests en tests/ y tests/ops/.
Exige que el total de tests ejecutados (result.testsRun) sea > 0.
Sale con código != 0 si algún test falla o si no se ejecuta ninguno.
"""

import sys
import os
import importlib.util
import unittest
from pathlib import Path


def discover_test_modules(base_dirs):
    """Devuelve lista de rutas a módulos de test (test_*.py)."""
    test_files = []
    for base in base_dirs:
        base_path = Path(base)
        if base_path.exists():
            for f in base_path.rglob("test_*.py"):
                # Evitar __pycache__ y archivos ocultos
                if "__pycache__" not in f.parts:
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
    for tf in test_files:
        try:
            module = load_module_from_path(tf)
            module_suite = unittest.TestLoader().loadTestsFromModule(module)
            count = module_suite.countTestCases()
            if count > 0:
                combined_suite.addTest(module_suite)
                print(f"  ✓ {tf}: {count} test(s)")
            else:
                print(f"  ⚠ {tf}: 0 tests (se omite)")
        except Exception as e:
            print(f"::error:: Error cargando {tf}: {e}")
            return 1

    total_tests = combined_suite.countTestCases()
    print(f"\nTotal de tests a ejecutar: {total_tests}")

    if total_tests == 0:
        print("::error:: No se descubrieron tests ejecutables (total = 0)")
        return 1

    # Ejecutar
    runner = unittest.TextTestRunner(verbosity=2, stream=sys.stdout)
    result = runner.run(combined_suite)

    # Validar: testsRun > 0 y sin fallos/errors
    if result.testsRun == 0:
        print("::error:: runner reportó testsRun = 0 (falso PASS vacuo)")
        return 1

    if result.failures or result.errors:
        print(f"::error:: {len(result.failures)} fallo(s), {len(result.errors)} error(es)")
        return 1

    print(f"\n✓ Todos los {result.testsRun} tests pasaron correctamente")
    return 0


if __name__ == "__main__":
    sys.exit(main())
