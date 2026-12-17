#!/usr/bin/env bash
# ==============================================================================
# scripts/agent/security-scan.sh — Auditoría Heurística de Seguridad para UIs y Satélites
# ==============================================================================
# Escáner estático determinista ($0 tokens) para código de aplicaciones web, UIs
# públicas y APIs de satélites o del ecosistema de Agent OS.
#
# Comprobaciones heurísticas nativas ($0 tokens, sin red):
#   1. Sinks XSS y bypass de sanitización en el DOM (dangerouslySetInnerHTML, innerHTML, eval).
#   2. Exposición accidental de credenciales/claves en variables de build públicas (NEXT_PUBLIC_, VITE_, etc.).
#   3. Políticas CSP excesivamente permisivas (unsafe-eval, unsafe-inline).
#   4. Rutas y Server Actions públicas sin validación de autenticación/sesión.
#   5. Debilidades de JWT e IDOR estático (alg: none, verify: false).
#
# Wrappers opcionales ($PATH, degradación transparente):
#   - semgrep (si está instalado en $PATH)
#   - gitleaks (si está instalado en $PATH)
#   - osv-scanner (si está instalado en $PATH)
#
# Códigos de salida:
#   0: Sin hallazgos bloqueantes (o todo limpio).
#   1: Hallazgos de severidad ALTA/CRÍTICA detectados (o en modo --strict si hay findings).
#   64: Error de sintaxis o argumentos CLI.
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CORE_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"

# shellcheck source=scripts/agent/lib/cli-help.sh
if [ -f "$SCRIPT_DIR/lib/cli-help.sh" ]; then
  source "$SCRIPT_DIR/lib/cli-help.sh"
fi

TARGET_PATH="."
STRICT_MODE=false
JSON_MODE=false
DIFF_TARGET=""
SKIP_TOOLS=false

for arg in "$@"; do
  if [ "$arg" = "-h" ] || [ "$arg" = "--help" ]; then
    if command -v show_help >/dev/null 2>&1; then
      show_help "security-scan.sh" \
        "bash scripts/agent/security-scan.sh [--path <DIR>] [--strict] [--json] [--diff <TARGET>] [--no-tools]" \
        "Escáner estático determinista (\$0 tokens) de seguridad para código de UI pública, frontend y APIs satélite." \
        "--path <DIR>          Directorio o archivo a escanear (defecto: directorio actual)." \
        "--strict              Sale con código 1 si detecta cualquier hallazgo (incluso medios/bajos)." \
        "--json                Emite los hallazgos en formato JSON estructurado." \
        "--diff <TARGET>       Escanea únicamente los archivos modificados en el diff indicado (ej: HEAD~1)." \
        "--no-tools            Omite la ejecución de wrappers opcionales (semgrep, gitleaks, osv-scanner)." \
        "-h, --help            Muestra este mensaje de ayuda." \
        "ejemplo: bash scripts/agent/security-scan.sh --path src --strict"
    else
      echo "Uso: bash scripts/agent/security-scan.sh [--path <DIR>] [--strict] [--json] [--diff <TARGET>]"
      exit 0
    fi
  fi
done

while [[ $# -gt 0 ]]; do
  case "$1" in
    --path) TARGET_PATH="${2:-.}"; shift 2 ;;
    --strict) STRICT_MODE=true; shift ;;
    --json) JSON_MODE=true; shift ;;
    --diff)
      if [[ $# -gt 1 && ! "$2" =~ ^-- ]]; then
        DIFF_TARGET="$2"
        shift 2
      else
        DIFF_TARGET="HEAD~1"
        shift 1
      fi
      ;;
    --no-tools) SKIP_TOOLS=true; shift ;;
    *) echo "❌ ERROR: Argumento desconocido: $1" >&2; exit 2 ;;
  esac
done

if [ ! -e "$TARGET_PATH" ]; then
  echo "❌ ERROR: La ruta especificada no existe: $TARGET_PATH" >&2
  exit 2
fi

# ==============================================================================
# 1. RESOLUCIÓN DE ARCHIVOS A ESCANEAR
# ==============================================================================
python3 - "$TARGET_PATH" "$DIFF_TARGET" "$STRICT_MODE" "$JSON_MODE" "$SKIP_TOOLS" << 'PYEOF'
import os
import sys
import json
import re
import subprocess

target_path = sys.argv[1]
diff_target = sys.argv[2]
strict_mode = sys.argv[3] == "true"
json_mode = sys.argv[4] == "true"
skip_tools = sys.argv[5] == "true"

# Extensiones de código frontend, scripts y configs
CODE_EXTENSIONS = {
    ".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs",
    ".vue", ".svelte", ".html", ".htm",
    ".py", ".go", ".rb", ".php"
}

IGNORED_DIRS = {
    "node_modules", ".git", ".next", "dist", "build", "coverage",
    ".turbo", ".cache", "vendor", "__pycache__", "public"
}

# Patrones de archivos a excluir por completo (assets compilados, bundles, etc.)
# Justificación: archivos no-fuente, generados automáticamente, no auditables linea por linea
IGNORED_FILE_PATTERNS = [
    r"\.min\.js$",      # Archivos JS minificados
    r"\.min\.css$",     # Archivos CSS minificados
    r"\.bundle\.js$",   # Bundles JS
    r"/assets/built/",  # Directorio de assets compilados
    r"/built/",         # built/ en cualquier ruta (Next.js static builds)
    r"/build/",         # build/ en cualquier ruta (Next.js static builds)
    r"/public/build/",  # Builds en public (Next.js)
    r"\.map$",          # Source maps
    r"/generated/",     # Código generado (ej: protobuf, GraphQL)
]

files_to_scan = []

if diff_target:
    try:
        cmd = ["git", "diff", "--name-only", "--diff-filter=ACMRT", diff_target]
        res = subprocess.run(cmd, capture_output=True, text=True, check=False)
        for line in res.stdout.splitlines():
            f = line.strip()
            if f and os.path.isfile(f):
                ext = os.path.splitext(f)[1].lower()
                if ext in CODE_EXTENSIONS or f.endswith(".env") or "middleware" in f:
                    files_to_scan.append(f)
    except Exception:
        pass
else:
    if os.path.isfile(target_path):
        files_to_scan.append(target_path)
    else:
        for root, dirs, files in os.walk(target_path):
            dirs[:] = [d for d in dirs if d not in IGNORED_DIRS and not d.startswith(".")]
            for f in files:
                ext = os.path.splitext(f)[1].lower()
                if ext in CODE_EXTENSIONS or f.startswith(".env") or f in {"next.config.js", "next.config.mjs", "vite.config.ts", "vite.config.js"}:
                    full = os.path.join(root, f)
                    files_to_scan.append(full)

findings = []

# ==============================================================================
# 2. CARGA DE REGLAS DE IGNORADO (.security-scan-ignore + comentarios inline)
# ==============================================================================

# Cargar reglas del archivo .security-scan-ignore en el directorio objetivo
if os.path.isdir(target_path):
    ignore_file = os.path.join(target_path, ".security-scan-ignore")
else:
    ignore_file = os.path.join(os.path.dirname(target_path) or ".", ".security-scan-ignore")

ignore_rules = []
ignore_errors = []
# T-291: formato exigido `ruta:regla # justificación (expira: YYYY-MM-DD)`.
# Ignore sin justificación, sin caducidad o expirado = fallo del escaneo,
# nunca exención silenciosa.
import datetime
IGNORE_RE = re.compile(r"^(?P<pat>.+?)\s+#\s+(?P<why>.+?)\s+\(expira:\s*(?P<exp>\d{4}-\d{2}-\d{2})\)\s*$")
if os.path.isfile(ignore_file):
    with open(ignore_file, "r", encoding="utf-8", errors="ignore") as igf:
        for raw_ig in igf:
            ig = raw_ig.strip()
            if not ig or ig.startswith("#"):
                continue
            m = IGNORE_RE.match(ig)
            if not m:
                ignore_errors.append(f"ignore sin formato ruta:regla # justificación (expira: YYYY-MM-DD): {ig}")
                continue
            try:
                exp = datetime.date.fromisoformat(m.group("exp"))
            except ValueError:
                ignore_errors.append(f"ignore con caducidad inválida: {ig}")
                continue
            if exp < datetime.date.today():
                ignore_errors.append(f"ignore expirado el {exp.isoformat()}: {ig}")
                continue
            ignore_rules.append(m.group("pat").strip())

def is_ignored(f_path_val, line_text, rule_id, prev_line_text=""):
    """
    Determina si un hallazgo debe ignorarse basándose en:
    1. Comentario inline `security-scan-ignore` en la línea actual o la
       inmediatamente anterior (con `#`, `//` o sin delimitador, con o sin
       sufijo tras el marcador).
    2. Archivo `.security-scan-ignore` del directorio objetivo: cada línea
       es un patrón que se compara contra la ruta normalizada, el texto de
       la línea o el rule_id. Las líneas en blanco y las que empiezan por
       `#` son comentarios del propio fichero de exclusiones (salvo que el
       patrón contenga el marcador, que se respeta como exclusión inline).
    """
    # Marcador inline: `# security-scan-ignore`, `// security-scan-ignore`,
    # o el token suelto en código. Se acepta cualquier sufijo tras el token
    # (p. ej. la justificación) para no depender del final de línea.
    if "security-scan-ignore" in line_text or "security-scan-ignore" in prev_line_text:
        return True
    norm_path = f_path_val.lstrip("./")
    for pattern in ignore_rules:
        if pattern in norm_path or pattern in line_text or pattern == rule_id:
            return True
    return False


def matches_ignored_pattern(f_path):
    """Verifica si el archivo coincide con algún patrón de exclusión."""
    for pattern in IGNORED_FILE_PATTERNS:
        if re.search(pattern, f_path):
            return True
    return False

# ==============================================================================
# 3. PATRONES HEURÍSTICOS DE SEGURIDAD ($0 TOKENS)
# ==============================================================================

# A. XSS & Inyección de DOM
DOM_SINKS = [
    (r"dangerouslySetInnerHTML\s*=", "XSS_DANGEROUS_HTML", "HIGH", "Uso de dangerouslySetInnerHTML sin desinfección comprobada"),
    (r"\.innerHTML\s*=", "XSS_INNER_HTML", "HIGH", "Asignación directa a innerHTML en manipulación del DOM"),
    (r"\.outerHTML\s*=", "XSS_OUTER_HTML", "MED", "Asignación a outerHTML"),
    (r"document\.write\(", "XSS_DOC_WRITE", "HIGH", "Inyección mediante document.write"),
    (r"(?<![a-zA-Z0-9_])eval\(", "CODE_INJECTION_EVAL", "CRITICAL", "Ejecución dinámica de código con eval()"),
    (r"new\s+Function\(", "CODE_INJECTION_FUNCTION", "HIGH", "Construcción dinámica con new Function()")
]

# B. Exposición de secretos reales expuestos al cliente
# Nota: NEXT_PUBLIC_*, VITE_*, REACT_APP_*, PUBLIC_* son intencionalmente públicos en Next.js/Vite.
# Sólo se flaggean variables que NO sigan el patrón público pero que aún se expongan al build.
PUBLIC_ENV_PATTERNS = [
    # Variables de entorno que NO son públicas pero se exportan al cliente (riesgo real)
    (r"\b(SECRET|PRIVATE_KEY|CLEAR_TEXT|API_KEY_SECRET)\s*=\s*['\"][^'\"]+['\"]",
     "EXPOSED_SECRET_CLIENT", "CRITICAL", "Secreto explícitamente exportado al cliente (no es NEXT_PUBLIC)"),
    (r"\bprocess\.env\.(SECRET|PRIVATE_KEY|CLEAR_TEXT)\b",
     "EXPOSED_SECRET_REF_CLIENT", "CRITICAL", "Referencia a secreto que podría filtrarse al bundle"),
    # T-291: el prefijo público no exime sufijos sensibles. Una variable
    # NEXT_PUBLIC_*SERVICE_ROLE_KEY / *SECRET* / *PRIVATE* se publica en el
    # bundle del cliente igual que cualquier NEXT_PUBLIC_*: es fuga, no diseño.
    (r"\b(NEXT_PUBLIC_|VITE_|REACT_APP_|PUBLIC_)[A-Z0-9_]*(SERVICE_ROLE|SECRET|PRIVATE|CLEAR_TEXT)[A-Z0-9_]*\b",
     "EXPOSED_SECRET_PUBLIC_PREFIX", "CRITICAL", "Sufijo sensible con prefijo público: se publica en el bundle del cliente"),
]

# T-291: redacción obligatoria de snippets. Ningún hallazgo imprime el
# valor: se enmascara todo literal entrecomillado y todo token largo.
def redact_snippet(text):
    text = re.sub(r"(['\"])[^'\"]{4,}\1", r"\1<redacted>\1", text)
    text = re.sub(r"\b[A-Za-z0-9_\-]{24,}\b", "<redacted>", text)
    return text

# C. Políticas CSP inseguras
CSP_PERMISSIVE = [
    (r"Content-Security-Policy.*'(unsafe-eval|unsafe-inline)'", "CSP_UNSAFE_DIRECTIVE", "MED", "Directiva CSP con 'unsafe-eval' o 'unsafe-inline'")
]

# D. JWT y Autorización
AUTH_PATTERNS = [
    (r"alg[\"'\s:=]+none", "JWT_ALG_NONE", "CRITICAL", "Algoritmo JWT 'none' permitido"),
    (r"verify\s*[:=]\s*(false|False|None)", "JWT_NO_VERIFY", "CRITICAL", "Verificación de firma JWT desactivada"),
    (r"jwt\.decode\([^)]*verify\s*=\s*False", "JWT_NO_VERIFY_CALL", "CRITICAL", "jwt.decode con verificación omitida")
]

# E. Server Actions sin autenticación evidente (Next.js / frameworks modernos)
SERVER_ACTION_MARKER = re.compile(r"['\"]use server['\"]")
AUTH_CHECK_MARKER = re.compile(r"(auth\(|getSession\(|verifySession\(|requireAuth\(|session\.|currentUser\()")

for f_path in files_to_scan:
    # Saltar archivos que coinciden con patrones de exclusión (assets compilados)
    if matches_ignored_pattern(f_path):
        continue

    try:
        with open(f_path, "r", encoding="utf-8", errors="ignore") as f:
            lines = f.readlines()
    except Exception:
        continue

    file_text = "".join(lines)
    is_server_action_file = bool(SERVER_ACTION_MARKER.search(file_text))

    for idx, line in enumerate(lines, start=1):
        clean_line = line.strip()
        # Saltar comentarios y directivas
        if clean_line.startswith("//") or clean_line.startswith("#") or clean_line.startswith("/*"):
            # Sin embargo, permitir que el comentario inline sea evaluado por is_ignored
            # (los comentarios que empiezan con // o # no se procesan como hallazgos,
            # pero sus líneas adyacentes pueden contener codigo relevante)
            continue

        # A. DOM Sinks
        prev_line = lines[idx - 2] if idx >= 2 else ""
        for pat, rule_id, sev, desc in DOM_SINKS:
            if re.search(pat, line) and not is_ignored(f_path, line, rule_id, prev_line):
                findings.append({
                    "rule": rule_id,
                    "severity": sev,
                    "file": f_path,
                    "line": idx,
                    "snippet": redact_snippet(clean_line[:120]),
                    "description": desc
                })

        # B. Secret exposure
        for pat, rule_id, sev, desc in PUBLIC_ENV_PATTERNS:
            if re.search(pat, line) and not is_ignored(f_path, line, rule_id, prev_line):
                findings.append({
                    "rule": rule_id,
                    "severity": sev,
                    "file": f_path,
                    "line": idx,
                    "snippet": redact_snippet(clean_line[:120]),
                    "description": desc
                })

        # C. CSP Permisivo
        for pat, rule_id, sev, desc in CSP_PERMISSIVE:
            if re.search(pat, line) and not is_ignored(f_path, line, rule_id, prev_line):
                findings.append({
                    "rule": rule_id,
                    "severity": sev,
                    "file": f_path,
                    "line": idx,
                    "snippet": redact_snippet(clean_line[:120]),
                    "description": desc
                })

        # D. Auth / JWT
        for pat, rule_id, sev, desc in AUTH_PATTERNS:
            if re.search(pat, line, re.IGNORECASE) and not is_ignored(f_path, line, rule_id, prev_line):
                findings.append({
                    "rule": rule_id,
                    "severity": sev,
                    "file": f_path,
                    "line": idx,
                    "snippet": redact_snippet(clean_line[:120]),
                    "description": desc
                })

    # E. Server actions sin chequeo de sesión
    if is_server_action_file and not AUTH_CHECK_MARKER.search(file_text):
        if "export async function" in file_text:
            findings.append({
                "rule": "UNPROTECTED_SERVER_ACTION",
                "severity": "HIGH",
                "file": f_path,
                "line": 1,
                "snippet": "'use server' file without session/auth check",
                "description": "Archivo con Server Actions exportadas sin invocación visible de verificación de sesión"
            })

# ==============================================================================
# 4. WRAPPERS DE HERRAMIENTAS CLI EXTERNAS ($PATH)
# ==============================================================================
tools_status = {}
if not skip_tools:
    # 1. gitleaks
    if subprocess.run(["which", "gitleaks"], capture_output=True).returncode == 0:
        try:
            gl_cmd = ["gitleaks", "detect", "--no-git", "--source", target_path, "--report-format", "json"]
            gl_res = subprocess.run(gl_cmd, capture_output=True, text=True, check=False)
            tools_status["gitleaks"] = "active"
            if gl_res.stdout:
                try:
                    gl_data = json.loads(gl_res.stdout)
                    for item in gl_data:
                        findings.append({
                            "rule": "GITLEAKS_SECRET",
                            "severity": "CRITICAL",
                            "file": item.get("File", target_path),
                            "line": item.get("StartLine", 1),
                            "snippet": item.get("Description", "Credencial detectada por gitleaks"),
                            "description": f"Secreto identificado: {item.get('RuleID', 'generic-secret')}"
                        })
                except Exception:
                    pass
        except Exception:
            tools_status["gitleaks"] = "error"
    else:
        tools_status["gitleaks"] = "not_installed"

    # 2. semgrep
    if subprocess.run(["which", "semgrep"], capture_output=True).returncode == 0:
        try:
            sg_cmd = ["semgrep", "scan", "--config=auto", "--json", target_path]
            sg_res = subprocess.run(sg_cmd, capture_output=True, text=True, timeout=15, check=False)
            tools_status["semgrep"] = "active"
            if sg_res.stdout:
                try:
                    sg_data = json.loads(sg_res.stdout)
                    for item in sg_data.get("results", []):
                        extra = item.get("extra", {})
                        sg_sev = extra.get("severity", "WARNING").upper()
                        norm_sev = "HIGH" if sg_sev == "ERROR" else ("MED" if sg_sev == "WARNING" else "LOW")
                        findings.append({
                            "rule": f"SEMGREP_{item.get('check_id', 'finding')}",
                            "severity": norm_sev,
                            "file": item.get("path", target_path),
                            "line": item.get("start", {}).get("line", 1),
                            "snippet": redact_snippet(extra.get("message", "")[:120]),
                            "description": f"Semgrep finding: {item.get('check_id')}"
                        })
                except Exception:
                    pass
        except Exception:
            tools_status["semgrep"] = "error"
    else:
        tools_status["semgrep"] = "not_installed"

    # 3. osv-scanner
    if subprocess.run(["which", "osv-scanner"], capture_output=True).returncode == 0:
        try:
            osv_cmd = ["osv-scanner", "scan", "--json", target_path]
            osv_res = subprocess.run(osv_cmd, capture_output=True, text=True, timeout=15, check=False)
            tools_status["osv-scanner"] = "active"
            if osv_res.stdout:
                try:
                    osv_data = json.loads(osv_res.stdout)
                    for res_item in osv_data.get("results", []):
                        for pkg in res_item.get("packages", []):
                            for vuln in pkg.get("vulnerabilities", []):
                                findings.append({
                                    "rule": f"OSV_{vuln.get('id', 'VULN')}",
                                    "severity": "HIGH",
                                    "file": res_item.get("source", {}).get("path", target_path),
                                    "line": 1,
                                    "snippet": f"Paquete vulnerable: {pkg.get('package', {}).get('name')}",
                                    "description": f"Vulnerabilidad detectada por osv-scanner: {vuln.get('id')}"
                                })
                except Exception:
                    pass
        except Exception:
            tools_status["osv-scanner"] = "error"
    else:
        tools_status["osv-scanner"] = "not_installed"

# ==============================================================================
# 5. SALIDA Y CÁLCULO DE CÓDIGOS DE FINALIZACIÓN
# ==============================================================================
for _ie in ignore_errors:
    findings.append({
        "rule": "IGNORE_INVALIDO",
        "severity": "CRITICAL",
        "file": ignore_file,
        "line": 1,
        "snippet": redact_snippet(_ie[:120]),
        "description": "Ignore de .security-scan-ignore sin justificación/caducidad válida o expirado (T-291)"
    })

sev_counts = {"CRITICAL": 0, "HIGH": 0, "MED": 0, "LOW": 0}
for f in findings:
    sev = f.get("severity", "LOW")
    sev_counts[sev] = sev_counts.get(sev, 0) + 1

has_critical_or_high = (sev_counts["CRITICAL"] > 0 or sev_counts["HIGH"] > 0)
exit_code = 0
if has_critical_or_high:
    exit_code = 1
elif strict_mode and len(findings) > 0:
    exit_code = 1

if json_mode:
    out = {
        "status": "FAIL" if exit_code != 0 else "PASS",
        "scanned_files_count": len(files_to_scan),
        "findings_count": len(findings),
        "severity_summary": sev_counts,
        "tools_detected": tools_status,
        "findings": findings,
        "exit_code": exit_code
    }
    print(json.dumps(out, indent=2))
else:
    print("======================================================")
    print("  SECURITY SCAN: AUDITORÍA DEFENSIVA DE UIs Y CÓDIGO  ")
    print("======================================================")
    print(f"Ruta auditada:       {target_path}")
    print(f"Archivos analizados: {len(files_to_scan)}")
    print(f"Total de hallazgos:  {len(findings)}")
    print(f"Resumen de severidad: CRITICAL={sev_counts['CRITICAL']} HIGH={sev_counts['HIGH']} MED={sev_counts['MED']} LOW={sev_counts['LOW']}")
    if tools_status:
        tools_str = ", ".join([f"{k}:{v}" for k, v in tools_status.items()])
        print(f"Herramientas CLI:    {tools_str}")
    print("------------------------------------------------------")

    if not findings:
        print("  ✅ CERO HALLAZGOS DE VULNERABILIDAD O FUGA.")
    else:
        print(f"{'SEV':<8} | {'REGLA':<22} | {'UBICACIÓN':<30} | EVIDENCIA")
        print("-" * 80)
        for f in findings:
            loc = f"{f['file']}:{f['line']}"
            if len(loc) > 30:
                loc = "..." + loc[-27:]
            print(f"{f['severity']:<8} | {f['rule'][:22]:<22} | {loc:<30} | {f['snippet'][:40]}")

    print("======================================================")
    if exit_code == 0:
        print("  🛡️  VEREDICTO: APTO (Sin vulnerabilidades bloqueantes)")
    else:
        print("  ❌ VEREDICTO: NO APTO (Hallazgos de seguridad bloqueantes)")
    print("======================================================")

sys.exit(exit_code)
PYEOF
