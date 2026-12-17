"""Tests for security-scan.sh and audit-web-compliance.sh scripts.

Tests cover:
1. security-scan.sh:
   - Detects real findings (dangerouslySetInnerHTML in .tsx) without exclusions.
   - Suppresses findings when .security-scan-ignore exists in target directory.
   - Suppresses findings with inline security-scan-ignore comment (same line or previous line).

2. audit-web-compliance.sh:
   - --help mentions --geo.
   - Without --geo works identically (backward compatibility).
   - With --geo over a complete fixture (llms.txt, robots.txt allowing IA crawlers,
     HTML/TSX with application/ld+json, middleware.ts with security headers) passes clean.
   - With --geo over a fixture without llms.txt reports the absence in GEO.
"""

import os
import subprocess
import tempfile
import shutil
import unittest
from pathlib import Path

# Root of the repository (three levels up from tests/ops/test_*.py)
REPO_ROOT = Path(__file__).resolve().parents[2]


class TestSecurityScan(unittest.TestCase):
    """Tests for scripts/agent/security-scan.sh."""

    def setUp(self):
        """Create temporary directories and test files."""
        self.tmpdir = tempfile.mkdtemp()
        self.original_dir = os.getcwd()

        # Create a .tsx file with dangerouslySetInnerHTML (no exclusion)
        self.tsx_with_danger = os.path.join(self.tmpdir, "Component.tsx")
        with open(self.tsx_with_danger, "w") as f:
            f.write('<div>\n  <span dangerouslySetInnerHTML={{ __html: content }} />\n</div>\n')

        # Create a .tsx file with dangerouslySetInnerHTML and .security-scan-ignore
        self.tsx_with_ignore_file = os.path.join(self.tmpdir, "Component2.tsx")
        with open(self.tsx_with_ignore_file, "w") as f:
            f.write('<div>\n  <span dangerouslySetInnerHTML={{ __html: content }} />\n</div>\n')

        # Create .security-scan-ignore file
        ignore_file = os.path.join(self.tmpdir, ".security-scan-ignore")
        with open(ignore_file, "w") as f:
            f.write("Component2.tsx # fixture de test (expira: 2027-06-30)\n")

        # Create a .tsx file with inline security-scan-ignore comment on the same line
        self.tsx_inline_same_line = os.path.join(self.tmpdir, "Component3.tsx")
        with open(self.tsx_inline_same_line, "w") as f:
            f.write('<div>\n  <span dangerouslySetInnerHTML={{ __html: content }} />  {/* security-scan-ignore */}\n</div>\n')

        # Create a .tsx file with inline security-scan-ignore comment on the previous line
        self.tsx_inline_prev_line = os.path.join(self.tmpdir, "Component4.tsx")
        with open(self.tsx_inline_prev_line, "w") as f:
            f.write('<div>\n  // security-scan-ignore\n  <span dangerouslySetInnerHTML={{ __html: content }} />\n</div>\n')

    def tearDown(self):
        """Clean up."""
        os.chdir(self.original_dir)
        shutil.rmtree(self.tmpdir, ignore_errors=True)

    def _run_security_scan(self, target_path, extra_args=None):
        """Run security-scan.sh and return (exit_code, stdout, stderr)."""
        cmd = ["bash", str(REPO_ROOT / "scripts/agent/security-scan.sh"), "--path", target_path]
        if extra_args:
            cmd.extend(extra_args)
        result = subprocess.run(cmd, capture_output=True, text=True, cwd=self.tmpdir)
        return result.returncode, result.stdout, result.stderr

    def test_detects_dangerouslysetinnerhtml_without_exclusions(self):
        """security-scan.sh detects dangerouslySetInnerHTML in .tsx without exclusions."""
        exit_code, stdout, stderr = self._run_security_scan(self.tsx_with_danger)
        self.assertIn("XSS_DANGEROUS_HTML", stdout, "Should detect dangerouslySetInnerHTML finding")
        # Exit code 1 means findings were detected
        self.assertNotEqual(exit_code, 0, "Should exit with code 1 when findings detected")

    def test_suppresses_with_security_scan_ignore_file(self):
        """security-scan.sh suppresses findings when .security-scan-ignore exists."""
        exit_code, stdout, stderr = self._run_security_scan(self.tsx_with_ignore_file)
        # Should not detect the finding because .security-scan-ignore is present
        self.assertNotIn("XSS_DANGEROUS_HTML", stdout, "Should suppress finding with .security-scan-ignore file")
        # Exit code 0 means no critical/high findings
        self.assertEqual(exit_code, 0, "Should exit with code 0 when finding is suppressed")

    def test_suppresses_with_inline_security_scan_ignore_same_line(self):
        """security-scan.sh suppresses finding with inline security-scan-ignore on same line."""
        exit_code, stdout, stderr = self._run_security_scan(self.tsx_inline_same_line)
        self.assertNotIn("XSS_DANGEROUS_HTML", stdout, "Should suppress finding with inline comment on same line")
        self.assertEqual(exit_code, 0, "Should exit with code 0")

    def test_suppresses_with_inline_security_scan_prev_line(self):
        """security-scan.sh suppresses finding with inline security-scan-ignore on previous line."""
        exit_code, stdout, stderr = self._run_security_scan(self.tsx_inline_prev_line)
        self.assertNotIn("XSS_DANGEROUS_HTML", stdout, "Should suppress finding with inline comment on previous line")
        self.assertEqual(exit_code, 0, "Should exit with code 0")


class TestAuditWebComplianceGeo(unittest.TestCase):
    """Tests for scripts/agent/audit-web-compliance.sh --geo mode."""

    def setUp(self):
        """Create temporary directories and test fixtures."""
        self.tmpdir = tempfile.mkdtemp()
        self.original_dir = os.getcwd()

        # Fixture A: Complete fixture with all GEO elements
        self.complete_fixture = os.path.join(self.tmpdir, "complete-fixture")
        os.makedirs(self.complete_fixture, exist_ok=True)

        # package.json with vanilla-cookieconsent
        with open(os.path.join(self.complete_fixture, "package.json"), "w") as f:
            f.write('{"name": "test-app", "dependencies": {}, "scripts": {}}\n')

        # vanilla-cookieconsent declaration (in package.json)
        # app/aviso-legal/page.tsx
        os.makedirs(os.path.join(self.complete_fixture, "app", "aviso-legal"), exist_ok=True)
        with open(os.path.join(self.complete_fixture, "app", "aviso-legal", "page.tsx"), "w") as f:
            f.write('<p>Aviso Legal</p>')

        # app/politica-privacidad/page.tsx
        os.makedirs(os.path.join(self.complete_fixture, "app", "politica-privacidad"), exist_ok=True)
        with open(os.path.join(self.complete_fixture, "app", "politica-privacidad", "page.tsx"), "w") as f:
            f.write('<p>Política de Privacidad</p>')

        # app/politica-cookies/page.tsx
        os.makedirs(os.path.join(self.complete_fixture, "app", "politica-cookies"), exist_ok=True)
        with open(os.path.join(self.complete_fixture, "app", "politica-cookies", "page.tsx"), "w") as f:
            f.write('<p>Política de Cookies</p>')

        # public/sitemap.xml con <urlset>
        os.makedirs(os.path.join(self.complete_fixture, "public"), exist_ok=True)
        with open(os.path.join(self.complete_fixture, "public", "sitemap.xml"), "w") as f:
            f.write('<?xml version="1.0" encoding="UTF-8"?>\n'
                    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
                    '  <url><loc>https://example.com</loc></url>\n'
                    '</urlset>')

        # llms.txt
        with open(os.path.join(self.complete_fixture, "llms.txt"), "w") as f:
            f.write("# llms.txt\n"
                    "Title: Precio orientativo\n"
                    "Offer: 29€ - 49€\n"
                    "KeyPages: /ofertas, /productos\n")

        # robots.txt allowing IA crawlers
        with open(os.path.join(self.complete_fixture, "robots.txt"), "w") as f:
            f.write("User-agent: GPTBot\n"
                    "Allow: /\n"
                    "User-agent: ClaudeBot\n"
                    "Allow: /\n"
                    "User-agent: PerplexityBot\n"
                    "Allow: /\n"
                    "User-agent: CCBot\n"
                    "Allow: /\n")

        # HTML file with JSON-LD application/ld+json
        with open(os.path.join(self.complete_fixture, "index.html"), "w") as f:
            f.write('<html><head>'
                    '<script type="application/ld+json">'
                    '{"@context": "https://schema.org", "@type": "Offer", "name": "Producto"}'
                    '</script>'
                    '</head><body><h1>Test</h1></body></html>')

        # middleware.ts with security headers
        with open(os.path.join(self.complete_fixture, "middleware.ts"), "w") as f:
            f.write('export const config = {\n'
                    '  middleware: ["middleware.ts"]\n'
                    '}\n'
                    'export default async function middleware(req) {\n'
                    '  return NextResponse.next({\n'
                    '    headers: {\n'
                    '      "Content-Security-Policy": "default-src \"self\"",\n'
                    '      "Strict-Transport-Security": "max-age=31536000; includeSubDomains",\n'
                    '      "X-Frame-Options": "DENY",\n'
                    '      "X-Content-Type-Options": "nosniff",\n'
                    '      "Referrer-Policy": "strict-origin-when-cross-origin"\n'
                    '    }\n'
                    '  })\n'
                    '})\n')

        # Fixture B: Missing llms.txt
        self.without_llms_fixture = os.path.join(self.tmpdir, "without-llms-fixture")
        os.makedirs(self.without_llms_fixture, exist_ok=True)

        # robots.txt allowing IA crawlers (but no llms.txt)
        with open(os.path.join(self.without_llms_fixture, "robots.txt"), "w") as f:
            f.write("User-agent: GPTBot\n"
                    "Allow: /\n")

        # HTML file with JSON-LD application/ld+json
        with open(os.path.join(self.without_llms_fixture, "index.html"), "w") as f:
            f.write('<html><head>'
                    '<script type="application/ld+json">'
                    '{"@context": "https://schema.org", "@type": "Offer", "name": "Producto"}'
                    '</script>'
                    '</head><body><h1>Test</h1></body></html>')

        # middleware.ts with security headers
        with open(os.path.join(self.without_llms_fixture, "middleware.ts"), "w") as f:
            f.write('export const config = {\n'
                    '  middleware: ["middleware.ts"]\n'
                    '}\n'
                    'export default async function middleware(req) {\n'
                    '  return NextResponse.next({\n'
                    '    headers: {\n'
                    '      "Content-Security-Policy": "default-src \"self\"",\n'
                    '      "Strict-Transport-Security": "max-age=31536000; includeSubDomains",\n'
                    '      "X-Frame-Options": "DENY",\n'
                    '      "X-Content-Type-Options": "nosniff",\n'
                    '      "Referrer-Policy": "strict-origin-when-cross-origin"\n'
                    '    }\n'
                    '  })\n'
                    '})\n')

    def tearDown(self):
        """Clean up."""
        os.chdir(self.original_dir)
        shutil.rmtree(self.tmpdir, ignore_errors=True)

    def _run_audit_web_compliance(self, target_dir, extra_args=None):
        """Run audit-web-compliance.sh and return (exit_code, stdout, stderr)."""
        cmd = ["bash", str(REPO_ROOT / "scripts/agent/audit-web-compliance.sh"), "--path", target_dir]
        if extra_args:
            cmd.extend(extra_args)
        result = subprocess.run(cmd, capture_output=True, text=True, cwd=self.tmpdir)
        return result.returncode, result.stdout, result.stderr

    def test_help_mentions_geo(self):
        """--help mentions --geo flag."""
        result = subprocess.run(
            ["bash", str(REPO_ROOT / "scripts/agent/audit-web-compliance.sh"), "--help"],
            capture_output=True, text=True, cwd=self.tmpdir
        )
        self.assertIn("--geo", result.stdout, " --geo should be mentioned in help")

    def test_without_geo_backward_compatibility(self):
        """Without --geo works identically to historical behavior (no GEO checks)."""
        exit_code, stdout, stderr = self._run_audit_web_compliance(self.complete_fixture)
        # Without --geo, should not have GEO-related warnings
        # The score should be calculated without GEO penalties
        self.assertIn("Puntuación", stdout, "Should show score")
        # Should not have GEO warnings when --geo is not used
        self.assertNotIn("llms.txt", stdout.lower() or "", "Should not mention llms.txt without --geo")
        # Should exit 0 if no violations (complete fixture has all legal pages etc.)
        # Actually with complete fixture it should be compliant
        self.assertEqual(exit_code, 0, "Should be compliant without --geo for complete fixture")

    def test_with_geo_complete_fixture_passes(self):
        """With --geo over complete fixture passes clean (no warnings)."""
        exit_code, stdout, stderr = self._run_audit_web_compliance(self.complete_fixture, ["--geo"])
        self.assertEqual(exit_code, 0, "Complete fixture should pass with --geo")
        # Check that all GEO checks pass
        self.assertIn("llms.txt presente", stdout, "Should detect llms.txt")
        self.assertIn("robots permite crawlers de IA", stdout, "Should detect IA crawlers allowed in robots")
        self.assertIn("JSON-LD (application/ld+json) presente", stdout, "Should detect JSON-LD")

    def test_with_geo_without_llms_reports_absence(self):
        """With --geo over fixture without llms.txt reports the absence in GEO."""
        exit_code, stdout, stderr = self._run_audit_web_compliance(self.without_llms_fixture, ["--geo"])
        # Should have a warning about missing llms.txt
        self.assertIn("llms.txt (Ausente)", stdout, "Should report missing llms.txt")
        # Should not be compliant (has warnings)
        self.assertNotEqual(exit_code, 0, "Should not be compliant when llms.txt is missing")


if __name__ == "__main__":
    unittest.main()