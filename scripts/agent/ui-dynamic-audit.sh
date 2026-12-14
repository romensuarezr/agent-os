#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/ui-dynamic-audit.sh — Auditoría Dinámica de UIs con Playwright & axe-core
# ==============================================================================
# Escáner dinámico headless ($0 tokens de inferencia) para aplicaciones web, UIs
# públicas y APIs de satélites o del ecosistema de Agent OS.
#
# Comprobaciones dinámicas ($0 tokens):
#   1. Carga HTTP y detección de excepciones no capturadas de renderizado (pageerror).
#   2. Detección de errores críticos en consola del navegador (console.error).
#   3. Auditoría automatizada de accesibilidad WCAG A/AA mediante @axe-core/playwright.
#
# Principio de cero dependencias duras:
#   Aprovecha Node, Playwright y @axe-core/playwright cuando están presentes en el
#   entorno o en el satélite inspeccionado. Ante ausencia de navegador headless o
#   inconectividad de la URL, degrada limpiamente a estado SKIP (exit 0) a menos
#   que se especifique expresamente --require-tools.
#
# Códigos de salida:
#   0: PASS (sin violaciones severas) o SKIP limpio (degradación controlada).
#   1: FAIL (violaciones de accesibilidad o excepciones de runtime en --strict).
#   2: Error de sintaxis o argumentos CLI inválidos.
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CORE_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"

# shellcheck source=scripts/agent/lib/cli-help.sh
if [ -f "$SCRIPT_DIR/lib/cli-help.sh" ]; then
  source "$SCRIPT_DIR/lib/cli-help.sh"
fi

TARGET_URL=""
PROJECT_PATH="."
STRICT_MODE=false
JSON_MODE=false
TIMEOUT_SEC=30
REQUIRE_TOOLS=false
SCREENSHOT_MODE=false
VISION_MODE=false

for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    if command -v show_help >/dev/null 2>&1; then
      show_help "ui-dynamic-audit.sh" \
        "bash scripts/agent/ui-dynamic-audit.sh --url <URL> [--path <DIR>] [--strict] [--json] [--timeout <SEG>] [--require-tools] [--screenshot] [--vision]" \
        "Auditoría dinámica headless de renderizado y accesibilidad WCAG para UIs públicas." \
        "--url <URL>            URL HTTP/HTTPS a auditar (obligatorio, ej: http://localhost:3000)." \
        "--path <DIR>           Directorio del proyecto para resolver node_modules (defecto: .)." \
        "--strict               Falla con código 1 ante violaciones serious/critical o excepciones de consola." \
        "--json                 Emite los resultados en formato JSON estructurado." \
        "--timeout <SEG>        Timeout máximo de carga y análisis en segundos (defecto: 30)." \
        "--require-tools        Falla con código 1 si Node o Playwright no están instalados (en vez de SKIP)." \
        "--screenshot           Toma una captura de pantalla PNG de la página y guarda su ruta en el informe." \
        "--vision               Requiere --screenshot; analiza la captura con vision-describe.py y añade vision_summary al informe." \
        "-h, --help             Muestra este mensaje de ayuda." \
        "ejemplo: bash scripts/agent/ui-dynamic-audit.sh --url http://localhost:3000 --strict" \
        "ejemplo: bash scripts/agent/ui-dynamic-audit.sh --url http://localhost:3000 --screenshot --vision"
    else
      echo "Uso: bash scripts/agent/ui-dynamic-audit.sh --url <URL> [--path <DIR>] [--strict] [--json] [--timeout <SEG>] [--require-tools] [--screenshot] [--vision]"
      exit 0
    fi
  fi
done

while [[ $# -gt 0 ]]; do
  case "$1" in
    --url)
      TARGET_URL="${2:-}"
      shift 2
      ;;
    --path)
      PROJECT_PATH="${2:-.}"
      shift 2
      ;;
    --strict)
      STRICT_MODE=true
      shift
      ;;
    --json)
      JSON_MODE=true
      shift
      ;;
    --timeout)
      TIMEOUT_SEC="${2:-30}"
      shift 2
      ;;
    --require-tools)
      REQUIRE_TOOLS=true
      shift
      ;;
    --screenshot)
      SCREENSHOT_MODE=true
      shift
      ;;
    --vision)
      VISION_MODE=true
      shift
      ;;
    *)
      echo "❌ ERROR: Argumento desconocido: $1" >&2
      exit 2
      ;;
  esac
done

if [ -z "$TARGET_URL" ]; then
  echo "❌ ERROR: Debes indicar una URL a auditar con --url <URL> (ej: http://localhost:3000)." >&2
  exit 2
fi

if [ ! -d "$PROJECT_PATH" ]; then
  echo "❌ ERROR: El directorio especificado en --path no existe: $PROJECT_PATH" >&2
  exit 2
fi

if [ "$VISION_MODE" = true ] && [ "$SCREENSHOT_MODE" = false ]; then
  echo "❌ ERROR: --vision requiere --screenshot para analizar una captura." >&2
  exit 2
fi

REPO_ROOT="$CORE_ROOT"
SCREENSHOT_PATH=""

PROJECT_ABS="$(cd "$PROJECT_PATH" && pwd -P)"

log() {
  if [ "$JSON_MODE" = false ]; then
    echo -e "$@"
  else
    echo -e "$@" >&2
  fi
}

emit_skip() {
  local reason="$1"
  local details="$2"
  if [ "$REQUIRE_TOOLS" = true ]; then
    if [ "$JSON_MODE" = true ]; then
      python3 -c "import json, sys; print(json.dumps({'url': sys.argv[1], 'status': 'FAIL', 'reason': sys.argv[2], 'details': sys.argv[3], 'exit_code': 1}))" "$TARGET_URL" "$reason" "$details"
    else
      echo "❌ ERROR: $details (--require-tools activo)." >&2
    fi
    exit 1
  else
    if [ "$JSON_MODE" = true ]; then
      python3 -c "import json, sys; print(json.dumps({'url': sys.argv[1], 'status': 'SKIP', 'reason': sys.argv[2], 'details': sys.argv[3], 'exit_code': 0}))" "$TARGET_URL" "$reason" "$details"
    else
      echo "⏩ SKIP: $details. Auditoría dinámica omitida limpiamente."
    fi
    exit 0
  fi
}

# ------------------------------------------------------------------------------
# 1. Pre-flight de herramientas: Node.js y Playwright
# ------------------------------------------------------------------------------
if ! command -v node &>/dev/null; then
  emit_skip "node_missing" "Node.js no está instalado en el sistema"
fi

# Comprobar resolución de Playwright
HAS_PLAYWRIGHT=false
HAS_AXE=false

NODE_CHECK_SCRIPT='
const path = require("path");
const projectPath = process.argv[1];

function checkModule(modName) {
  try {
    require(modName);
    return true;
  } catch (e) {}
  try {
    const localMod = path.join(projectPath, "node_modules", modName);
    require(localMod);
    return true;
  } catch (e) {}
  return false;
}

const pw = checkModule("playwright") || checkModule("@playwright/test");
const axe = checkModule("@axe-core/playwright");

process.stdout.write(JSON.stringify({ playwright: pw, axe: axe }));
'

RESOLVED_TOOLS="$(node -e "$NODE_CHECK_SCRIPT" "$PROJECT_ABS" 2>/dev/null || echo '{"playwright":false,"axe":false}')"
HAS_PLAYWRIGHT="$(python3 -c "import json, sys; print(json.loads(sys.argv[1]).get('playwright', False))" "$RESOLVED_TOOLS" 2>/dev/null || echo "False")"
HAS_AXE="$(python3 -c "import json, sys; print(json.loads(sys.argv[1]).get('axe', False))" "$RESOLVED_TOOLS" 2>/dev/null || echo "False")"

if [ "$HAS_PLAYWRIGHT" != "True" ]; then
  emit_skip "playwright_missing" "Playwright no está instalado en el proyecto ($PROJECT_PATH/node_modules) ni en el entorno global"
fi

# ------------------------------------------------------------------------------
# 2. Pre-flight de conectividad: comprobar que la URL responde
# ------------------------------------------------------------------------------
URL_REACHABLE=false
if command -v curl &>/dev/null; then
  if curl -s -f -m 5 -k -I "$TARGET_URL" >/dev/null 2>&1 || curl -s -f -m 5 -k "$TARGET_URL" >/dev/null 2>&1; then
    URL_REACHABLE=true
  fi
else
  # Fallback con python urllib
  URL_REACHABLE="$(python3 -c "
import urllib.request, sys
try:
    req = urllib.request.Request(sys.argv[1], headers={'User-Agent': 'Agent-OS-Dynamic-Audit/1.0'})
    with urllib.request.urlopen(req, timeout=5) as res:
        print('True')
except Exception:
    print('False')
" "$TARGET_URL" 2>/dev/null || echo "False")"
fi

if [ "$URL_REACHABLE" != "true" ] && [ "$URL_REACHABLE" != "True" ]; then
  emit_skip "url_unreachable" "La URL objetivo '$TARGET_URL' no responde o no está disponible en la red local"
fi

# ------------------------------------------------------------------------------
# 3. Ejecución del Runner Headless con Node.js
# ------------------------------------------------------------------------------
log "🌐 [ui-dynamic-audit] Iniciando auditoría dinámica sobre '$TARGET_URL'..."
log "   Directorio:    $PROJECT_ABS"
log "   Playwright:    Disponible"
log "   axe-core:      $( [ "$HAS_AXE" = "True" ] && echo "Disponible" || echo "No instalado (análisis WCAG omitido)" )"
log "   Modo estricto: $STRICT_MODE"
log "   Timeout:       ${TIMEOUT_SEC}s"

AUDIT_RUNNER='
const path = require("path");
const fs = require("fs");
const os = require("os");

const targetUrl = process.argv[1];
const projectPath = process.argv[2];
const strictMode = process.argv[3] === "true";
const timeoutMs = parseInt(process.argv[4], 10) * 1000;
const screenshotRequested = process.argv[5] === "true";

function resolvePackage(pkgName) {
  try {
    return require(pkgName);
  } catch (e) {}
  try {
    return require(path.join(projectPath, "node_modules", pkgName));
  } catch (e) {}
  return null;
}

const playwright = resolvePackage("playwright") || resolvePackage("@playwright/test");
const axePlaywright = resolvePackage("@axe-core/playwright");

async function run() {
  const result = {
    url: targetUrl,
    status: "PASS",
    reason: "Audit completed successfully",
    tools: {
      node: true,
      playwright: true,
      axe_core: !!axePlaywright
    },
    audit: {
      http_status: 0,
      console_errors_count: 0,
      page_errors_count: 0,
      axe_violations_count: 0,
      violations_by_impact: {
        critical: 0,
        serious: 0,
        moderate: 0,
        minor: 0
      },
      page_errors: [],
      console_errors: [],
      violations: []
    },
    exit_code: 0
  };

  if (screenshotRequested) {
    const timestamp = new Date().toISOString().replace(/[:.]/g, "-");
    result.audit.screenshot_path = path.join(os.tmpdir(), `ui-audit-${timestamp}.png`);
  }

  let browser = null;
  try {
    browser = await playwright.chromium.launch({
      headless: true,
      args: ["--no-sandbox", "--disable-setuid-sandbox", "--disable-dev-shm-usage"]
    });

    const context = await browser.newContext({
      ignoreHTTPSErrors: true,
      viewport: { width: 1280, height: 800 }
    });
    const page = await context.newPage();

    page.on("pageerror", (err) => {
      result.audit.page_errors.push(String(err && err.message ? err.message : err));
    });

    page.on("console", (msg) => {
      if (msg.type() === "error") {
        result.audit.console_errors.push(msg.text());
      }
    });

    const response = await page.goto(targetUrl, {
      timeout: timeoutMs,
      waitUntil: "domcontentloaded"
    });

    if (response) {
      result.audit.http_status = response.status();
    }

    // Tomar captura si se solicita
    if (screenshotRequested && result.audit.screenshot_path) {
      try {
        await page.screenshot({ path: result.audit.screenshot_path, fullPage: true });
      } catch (screenshotErr) {
        result.audit.screenshot_error = String(screenshotErr && screenshotErr.message ? screenshotErr.message : screenshotErr);
        result.audit.screenshot_path = null;
      }
    }

    result.audit.page_errors_count = result.audit.page_errors.length;
    result.audit.console_errors_count = result.audit.console_errors.length;

    // Ejecutar análisis de accesibilidad si axe-core está presente
    if (axePlaywright) {
      try {
        const AxeBuilder = axePlaywright.default || axePlaywright;
        const builder = new AxeBuilder({ page });
        const axeResults = await builder.analyze();

        if (axeResults && Array.isArray(axeResults.violations)) {
          for (const v of axeResults.violations) {
            const impact = (v.impact || "minor").toLowerCase();
            if (result.audit.violations_by_impact[impact] !== undefined) {
              result.audit.violations_by_impact[impact]++;
            }
            result.audit.violations.push({
              id: v.id,
              impact: v.impact,
              description: v.description,
              nodes_count: Array.isArray(v.nodes) ? v.nodes.length : 0,
              help_url: v.helpUrl
            });
          }
          result.audit.axe_violations_count = result.audit.violations.length;
        }
      } catch (axeErr) {
        result.audit.axe_error = String(axeErr && axeErr.message ? axeErr.message : axeErr);
      }
    }

    // Determinar veredicto según modo estricto
    const critOrSerious = result.audit.violations_by_impact.critical + result.audit.violations_by_impact.serious;
    const hasRuntimeErrors = result.audit.page_errors_count > 0;

    if (strictMode) {
      if (critOrSerious > 0 || hasRuntimeErrors || (response && response.status() >= 400)) {
        result.status = "FAIL";
        result.exit_code = 1;
        result.reason = "Strict audit failed: accessibility violations or unhandled runtime errors detected";
      }
    } else {
      if (result.audit.violations_by_impact.critical > 0 || (response && response.status() >= 500)) {
        result.status = "FAIL";
        result.exit_code = 1;
        result.reason = "Audit failed: critical accessibility violations or server error";
      }
    }

  } catch (err) {
    result.status = "FAIL";
    result.exit_code = 1;
    result.reason = "Browser runtime error: " + (err && err.message ? err.message : String(err));
  } finally {
    if (browser) {
      await browser.close().catch(() => {});
    }
  }

  process.stdout.write(JSON.stringify(result));
}

run();
'

RAW_OUTPUT="$(node -e "$AUDIT_RUNNER" "$TARGET_URL" "$PROJECT_ABS" "$STRICT_MODE" "$TIMEOUT_SEC" "$SCREENSHOT_MODE" 2>/dev/null || true)"

if [ -z "$RAW_OUTPUT" ]; then
  emit_skip "execution_error" "Fallo al ejecutar el proceso headless de Playwright"
fi

# Análisis de visión si se solicita y hay captura
VISION_SUMMARY=""
if [ "$VISION_MODE" = true ] && [ "$SCREENSHOT_MODE" = true ]; then
  SCREENSHOT_PATH="$(python3 -c "import json, sys; data = json.loads(sys.argv[1]); print(data.get('audit', {}).get('screenshot_path') or '')" "$RAW_OUTPUT" 2>/dev/null || echo "")"
  
  if [ -n "$SCREENSHOT_PATH" ] && [ -f "$SCREENSHOT_PATH" ]; then
    VISION_OUTPUT="$(python3 "$REPO_ROOT/scripts/ops/vision-describe.py" --image "$SCREENSHOT_PATH" --json 2>/dev/null || true)"
    
    if [ -n "$VISION_OUTPUT" ]; then
      VISION_SUMMARY="$(python3 -c "import json, sys; data = json.loads(sys.argv[1]); print(data.get('description', ''))" "$VISION_OUTPUT" 2>/dev/null || echo "")"
      
      if [ -n "$VISION_SUMMARY" ]; then
        # Añadir vision_summary al RAW_OUTPUT
        RAW_OUTPUT="$(python3 -c "import json, sys; data = json.loads(sys.argv[1]); data['vision_summary'] = sys.argv[2]; print(json.dumps(data))" "$RAW_OUTPUT" "$VISION_SUMMARY" 2>/dev/null || echo "$RAW_OUTPUT")"
      fi
    fi
  fi
fi

FINAL_EXIT="$(python3 -c "import json, sys; print(json.loads(sys.argv[1]).get('exit_code', 0))" "$RAW_OUTPUT" 2>/dev/null || echo 0)"

if [ "$JSON_MODE" = true ]; then
  echo "$RAW_OUTPUT"
else
  python3 -c '
import json, sys

data = json.loads(sys.argv[1])
audit = data.get("audit", {})
impacts = audit.get("violations_by_impact", {})

print("")
print("======================================================")
print("  🎭 AUDITORÍA DINÁMICA DE UI (Playwright & axe-core) ")
print("======================================================")
print(f"  URL:              {data.get(\"url\")}")
print(f"  Estado:           {data.get(\"status\")} (código: {data.get(\"exit_code\")})")
print(f"  HTTP Status:      {audit.get(\"http_status\")}")
print(f"  Errores runtime:  {audit.get(\"page_errors_count\")} pageerror(s), {audit.get(\"console_errors_count\")} console.error(s)")
print(f"  Violaciones WCAG: {audit.get(\"axe_violations_count\")} total")
print(f"    - Críticas:     {impacts.get(\"critical\", 0)}")
print(f"    - Serias:       {impacts.get(\"serious\", 0)}")
print(f"    - Moderadas:    {impacts.get(\"moderate\", 0)}")
print(f"    - Menores:      {impacts.get(\"minor\", 0)}")
print("======================================================")

if audit.get("violations"):
    print("Top violaciones de accesibilidad:")
    for v in audit.get("violations", [])[:5]:
        print(f"  ⚠️  [{v.get(\"impact\", \"?\").upper()}] {v.get(\"id\")}: {v.get(\"description\")}")
    if len(audit.get("violations", [])) > 5:
        print(f"  ... y {len(audit.get(\"violations\")) - 5} violaciones adicionales.")
    print("======================================================")

if audit.get("screenshot_path"):
    print(f"  📷 Captura:       {audit.get(\"screenshot_path\")}")
    print("======================================================")

if data.get("vision_summary"):
    print("  👁️  Análisis de visión:")
    print(f"     {data.get(\"vision_summary\")}")
    print("======================================================")
' "$RAW_OUTPUT"
fi

exit "$FINAL_EXIT"
