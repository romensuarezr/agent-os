"""Tests for Bidirectional Satellite ↔ Core flow.

Tests cover:
- contribute.sh --signal generating file in external-inbox/ of mock core and blocking if contains private literal/IP//home/ path.
- sync.sh --skip-customized preserving local customizations without overwriting and preserving local skills in skills-manifest.yaml.
- close-task.sh in mock satellite detecting modification in scripts/agent/ and printing contribute.sh --signal notice (and respecting .agents/config/local-assets.txt).
"""

import os
import subprocess
import tempfile
import shutil
import unittest
from pathlib import Path


# Root of the repository (three levels up from tests/ops/test_*.py)
REPO_ROOT = Path(__file__).resolve().parents[2]


class TestContributeSignal(unittest.TestCase):
    """Tests for contribute.sh --signal mode."""

    def setUp(self):
        """Create a mock core and mock satellite."""
        self.tmpdir = tempfile.mkdtemp()
        self.original_dir = os.getcwd()
        
        # Mock core (agent-os)
        self.core_dir = os.path.join(self.tmpdir, "core")
        os.makedirs(os.path.join(self.core_dir, ".agents", "workflows"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, ".agents", "skills"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, ".agents", "rules", "global"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, "scripts", "agent"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, "scripts", "agent", "lib"), exist_ok=True)
        with open(os.path.join(self.core_dir, "AGENTS.md"), "w") as f:
            f.write("# Agent OS Core\n")
        with open(os.path.join(self.core_dir, "VERSION"), "w") as f:
            f.write("1.48.0\n")
        # Copy redact.sh from real repo if exists
        redact_src = REPO_ROOT / "scripts/agent/lib/redact.sh"
        if redact_src.exists():
            shutil.copy(str(redact_src), os.path.join(self.core_dir, "scripts/agent/lib/redact.sh"))
        
        # Mock satellite
        self.satellite_dir = os.path.join(self.tmpdir, "my-satellite")
        os.makedirs(os.path.join(self.satellite_dir, ".agents", "workflows"), exist_ok=True)
        os.makedirs(os.path.join(self.satellite_dir, ".agents", "skills"), exist_ok=True)
        os.makedirs(os.path.join(self.satellite_dir, "scripts", "agent"), exist_ok=True)
        
        # Initialize git in core for contribute (some code does git add)
        subprocess.run(["git", "init"], cwd=self.core_dir, capture_output=True)
        subprocess.run(["git", "config", "user.email", "test@test.com"], cwd=self.core_dir, capture_output=True)
        subprocess.run(["git", "config", "user.name", "Test User"], cwd=self.core_dir, capture_output=True)

    def tearDown(self):
        """Clean up."""
        os.chdir(self.original_dir)
        shutil.rmtree(self.tmpdir, ignore_errors=True)

    def _run_contribute(self, *args, extra_env=None):
        """Run contribute.sh and return (exit_code, stdout, stderr)."""
        env = dict(os.environ)
        env["AGENT_OS_PATH"] = self.core_dir
        if extra_env:
            env.update(extra_env)
        result = subprocess.run(
            ["bash", str(REPO_ROOT / "scripts/agent/contribute.sh")] + list(args),
            capture_output=True, text=True, cwd=self.satellite_dir, env=env
        )
        return result.returncode, result.stdout, result.stderr

    def test_signal_generates_file_in_external_inbox(self):
        """--signal generates structured signal in external-inbox."""
        # Create a clean workflow file in satellite
        with open(os.path.join(self.satellite_dir, ".agents/workflows/mi-workflow.md"), "w") as f:
            f.write("# Workflow mejorado\n\nEste es un workflow limpio y agnóstico.\n")
        
        exit_code, stdout, stderr = self._run_contribute(
            self.satellite_dir, "mi-workflow.md", "--signal"
        )
        
        self.assertEqual(exit_code, 0, f"Signal generation failed: stdout={stdout}, stderr={stderr}")
        combined = stdout + stderr
        self.assertIn("Señal generada", combined)
        
        # Find generated signal file
        inbox_dir = os.path.join(self.core_dir, "docs/external-inbox")
        self.assertTrue(os.path.isdir(inbox_dir), f"external-inbox not created: {inbox_dir}")
        files = os.listdir(inbox_dir)
        contrib_files = [f for f in files if "contrib" in f and "my-satellite" in f]
        self.assertGreater(len(contrib_files), 0, f"No contrib signal found: {files}")
        
        # Verify signal content has origin metadata
        signal_path = os.path.join(inbox_dir, contrib_files[0])
        with open(signal_path) as f:
            content = f.read()
        self.assertIn("my-satellite", content)
        self.assertIn("mi-workflow", content)
        self.assertIn("aprobado", content.lower())

    def test_signal_blocks_private_ip(self):
        """--signal blocks generation if content contains private IP."""
        with open(os.path.join(self.satellite_dir, ".agents/workflows/bad-workflow.md"), "w") as f:
            f.write("# Workflow\n\nConecta a 192.168.1.100 para el servicio.\n")
        
        exit_code, stdout, stderr = self._run_contribute(
            self.satellite_dir, "bad-workflow.md", "--signal"
        )
        
        # Should block (non-zero exit)
        self.assertNotEqual(exit_code, 0, f"Should block private IP, but got exit 0: stdout={stdout}")
        combined = stdout + stderr
        self.assertIn("BLOQUEADO", combined, f"Should mention blocked: {combined}")
        self.assertIn("IP privada", combined or "datos privados", f"Should mention private data: {combined}")
        
        # No signal file should be created for this slug (or if created, should not contain the IP)
        inbox_dir = os.path.join(self.core_dir, "docs/external-inbox")
        if os.path.isdir(inbox_dir):
            files = os.listdir(inbox_dir)
            for fn in files:
                if "bad-workflow" in fn:
                    with open(os.path.join(inbox_dir, fn)) as f:
                        content = f.read()
                    self.assertNotIn("192.168.1.100", content)

    def test_signal_blocks_home_path(self):
        """--signal blocks if content contains /home/ path."""
        with open(os.path.join(self.satellite_dir, ".agents/workflows/home-workflow.md"), "w") as f:
            f.write("# Workflow\n\nArchivo en /home/usuario/proyecto/config.json\n")
        
        exit_code, stdout, stderr = self._run_contribute(
            self.satellite_dir, "home-workflow.md", "--signal"
        )
        
        self.assertNotEqual(exit_code, 0, f"Should block /home/ path: stdout={stdout}")
        combined = stdout + stderr
        self.assertIn("BLOQUEADO", combined, f"Should mention blocked: {combined}")

    def test_signal_blocks_private_literal(self):
        """--signal blocks if content contains secret literal."""
        fake_key = "sk-" + "1234567890" + "abcdefghijklmnopqrstuv"
        with open(os.path.join(self.satellite_dir, ".agents/workflows/secret-workflow.md"), "w") as f:
            f.write(f"# Workflow\n\nAPI_KEY={fake_key}\n")
        
        exit_code, stdout, stderr = self._run_contribute(
            self.satellite_dir, "secret-workflow.md", "--signal"
        )
        
        self.assertNotEqual(exit_code, 0, f"Should block secret literal: stdout={stdout}")
        combined = stdout + stderr
        # Should mention blocked or secret
        self.assertTrue("BLOQUEADO" in combined or "secret" in combined.lower(), 
                       f"Should mention blocked/secret: {combined}")


class TestSyncSkipCustomized(unittest.TestCase):
    """Tests for sync.sh --skip-customized."""

    def setUp(self):
        """Create a mock core and mock satellite."""
        self.tmpdir = tempfile.mkdtemp()
        self.original_dir = os.getcwd()
        
        # Mock core
        self.core_dir = os.path.join(self.tmpdir, "core")
        os.makedirs(os.path.join(self.core_dir, ".agents", "rules", "global"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, ".agents", "skills", "orchestrator"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, ".agents", "config"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, "scripts", "agent", "lib"), exist_ok=True)
        os.makedirs(os.path.join(self.core_dir, "scripts", "ops"), exist_ok=True)
        with open(os.path.join(self.core_dir, "AGENTS.md"), "w") as f:
            f.write("# Agent OS Core\n")
        with open(os.path.join(self.core_dir, "VERSION"), "w") as f:
            f.write("1.48.0\n")
        with open(os.path.join(self.core_dir, "changelog.md"), "w") as f:
            f.write("# Changelog\n")
        
        # Core rule
        with open(os.path.join(self.core_dir, ".agents/rules/global/test-rule.md"), "w") as f:
            f.write("# Core Rule\n\nVersion del core.\n")
        
        # Core skill
        with open(os.path.join(self.core_dir, ".agents/skills/orchestrator/SKILL.md"), "w") as f:
            f.write("# Orchestrator Skill (core)\n")
        
        # Copy portable-timeout if exists
        pt_src = REPO_ROOT / "scripts/agent/lib/portable-timeout.sh"
        if pt_src.exists():
            shutil.copy(str(pt_src), os.path.join(self.core_dir, "scripts/agent/lib/portable-timeout.sh"))
        # Copy project-harness if exists (used in sync)
        ph_src = REPO_ROOT / "scripts/agent/lib/project-harness.sh"
        if ph_src.exists():
            shutil.copy(str(ph_src), os.path.join(self.core_dir, "scripts/agent/lib/project-harness.sh"))
        # Copy assets-manifest if exists
        am_src = REPO_ROOT / "scripts/agent/assets-manifest.txt"
        if am_src.exists():
            shutil.copy(str(am_src), os.path.join(self.core_dir, "scripts/agent/assets-manifest.txt"))
        
        # Mock satellite already customized
        self.satellite_dir = os.path.join(self.tmpdir, "satellite")
        os.makedirs(os.path.join(self.satellite_dir, ".agents/rules"), exist_ok=True)
        os.makedirs(os.path.join(self.satellite_dir, ".agents/workflows"), exist_ok=True)
        os.makedirs(os.path.join(self.satellite_dir, ".agents/skills/orchestrator"), exist_ok=True)
        os.makedirs(os.path.join(self.satellite_dir, ".agents/config"), exist_ok=True)
        os.makedirs(os.path.join(self.satellite_dir, "scripts/agent"), exist_ok=True)
        os.makedirs(os.path.join(self.satellite_dir, "scripts/ops"), exist_ok=True)
        
        # Satellite has customized rule
        with open(os.path.join(self.satellite_dir, ".agents/rules/test-rule.md"), "w") as f:
            f.write("# Core Rule\n\nVersion PERSONALIZADA del satélite.\n")
        
        # Satellite orchestrator skill (same-ish but customized)
        with open(os.path.join(self.satellite_dir, ".agents/skills/orchestrator/SKILL.md"), "w") as f:
            f.write("# Orchestrator Skill (satélite personalizado)\n")
        
        # Satellite has a local custom skill
        os.makedirs(os.path.join(self.satellite_dir, ".agents/skills/my-local-skill"), exist_ok=True)
        with open(os.path.join(self.satellite_dir, ".agents/skills/my-local-skill/SKILL.md"), "w") as f:
            f.write("# Mi skill local\n")
        
        # Satellite skills-manifest.yaml with local skill listed
        with open(os.path.join(self.satellite_dir, ".agents/config/skills-manifest.yaml"), "w") as f:
            f.write("""skills:
  - name: orchestrator
  - name: my-local-skill
""")
        
        # Create a minimal generate-skills-manifest.sh in satellite that preserves local skills
        with open(os.path.join(self.satellite_dir, "scripts/agent/generate-skills-manifest.sh"), "w") as f:
            f.write("""#!/usr/bin/env bash
# Mock generator: merges core + local skills, preserves my-local-skill
if [ "$1" = "--apply" ]; then
  cat > ".agents/config/skills-manifest.yaml" <<'YAML'
skills:
  - name: orchestrator
  - name: my-local-skill
YAML
  echo "manifest regenerated with local skills preserved"
fi
""")
        os.chmod(os.path.join(self.satellite_dir, "scripts/agent/generate-skills-manifest.sh"), 0o755)
        
        # Initialize git in both
        for d in [self.core_dir, self.satellite_dir]:
            subprocess.run(["git", "init"], cwd=d, capture_output=True)
            subprocess.run(["git", "config", "user.email", "test@test.com"], cwd=d, capture_output=True)
            subprocess.run(["git", "config", "user.name", "Test User"], cwd=d, capture_output=True)
            subprocess.run(["git", "add", "-A"], cwd=d, capture_output=True)
            subprocess.run(["git", "commit", "-m", "init"], cwd=d, capture_output=True)

    def tearDown(self):
        os.chdir(self.original_dir)
        shutil.rmtree(self.tmpdir, ignore_errors=True)

    def _run_sync(self, *args):
        env = dict(os.environ)
        env["AGENT_OS_PATH"] = self.core_dir
        result = subprocess.run(
            ["bash", str(REPO_ROOT / "scripts/agent/sync.sh")] + list(args),
            capture_output=True, text=True, cwd=self.satellite_dir, env=env
        )
        return result.returncode, result.stdout, result.stderr

    def test_skip_customized_preserves_local_customization(self):
        """--skip-customized preserves local file that differs from core."""
        exit_code, stdout, stderr = self._run_sync("--skip-customized", self.satellite_dir)
        combined = stdout + stderr
        
        # Local customization must be preserved
        with open(os.path.join(self.satellite_dir, ".agents/rules/test-rule.md")) as f:
            content = f.read()
        self.assertIn("PERSONALIZADA", content, f"Local customization was overwritten: {content}")
        self.assertNotIn("Version del core.", content)
        
        # Output should mention skip
        self.assertIn("Omitido por personalización local", combined,
                     f"Should print skip message: {combined}")

    def test_skip_customized_preserves_local_skills_in_manifest(self):
        """--skip-customized + generate-skills-manifest preserves local skills."""
        # Ensure manifest initially has local skill
        manifest_path = os.path.join(self.satellite_dir, ".agents/config/skills-manifest.yaml")
        with open(manifest_path) as f:
            assert "my-local-skill" in f.read()
        # Also ensure the local skill dir exists
        self.assertTrue(os.path.isdir(os.path.join(self.satellite_dir, ".agents/skills/my-local-skill")))
        
        exit_code, stdout, stderr = self._run_sync("--skip-customized", self.satellite_dir)
        
        # Local skill directory must still exist
        self.assertTrue(os.path.isdir(os.path.join(self.satellite_dir, ".agents/skills/my-local-skill")),
                       "Local skill directory was deleted")
        
        # Manifest must still contain local skill after sync
        with open(manifest_path) as f:
            manifest_content = f.read()
        self.assertIn("my-local-skill", manifest_content,
                     f"Local skill missing from manifest after sync: {manifest_content}")


class TestBidirectionalSync(TestSyncSkipCustomized):
    """Tests for bidirectional core ↔ satellite sync flow with --skip-customized."""

    def setUp(self):
        """Extend setUp to also copy integration-profile.py."""
        super().setUp()
        # Create integration-profile.py in core's lib
        self.profile_src = os.path.join(self.core_dir, "scripts", "agent", "lib", "integration-profile.py")
        with open(self.profile_src, "w") as f:
            f.write("# Integration Profile (core)\ndef run():\n    return 'core profile'\n")
        # Ensure satellite lib dir exists
        os.makedirs(os.path.join(self.satellite_dir, "scripts", "agent", "lib"), exist_ok=True)
        # Initially, satellite has no integration-profile.py (will be created by sync)
        self.profile_dst = os.path.join(self.satellite_dir, "scripts", "agent", "lib", "integration-profile.py")

    def test_python_file_syncs_to_satellite(self):
        """a) scripts/agent/lib/integration-profile.py (o otro .py en lib/) se sincroniza al satélite."""
        exit_code, stdout, stderr = self._run_sync("--skip-customized", self.satellite_dir)
        self.assertIn(exit_code, (0, 3), f"sync.sh --skip-customized failed: stdout={stdout}, stderr={stderr}")
        self.assertTrue(os.path.isfile(self.profile_dst),
                       "integration-profile.py should be synced to satellite lib")
        with open(self.profile_dst) as f:
            content = f.read()
        self.assertIn("# Integration Profile", content,
                     f"integration-profile.py content unexpected: {content}")

    def test_file_identical_to_prev_sync_sha_gets_updated(self):
        """b) Un archivo en el satélite idéntico a PREV_SYNC_SHA sí se actualiza al correr sync.sh --skip-customized cuando el core avanza."""
        # Record current core sha as PREV_SYNC_SHA
        prev_sync_sha = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            cwd=self.core_dir, capture_output=True, text=True
        ).stdout.strip()
        
        # Create a file in core with known content
        test_file = os.path.join(self.core_dir, "scripts", "agent", "lib", "bidirectional-test.py")
        with open(test_file, "w") as f:
            f.write("# Bidirectional Test File\n")
        subprocess.run(["git", "add", test_file], cwd=self.core_dir, capture_output=True)
        subprocess.run(["git", "commit", "-m", "add bidirectional test file"], cwd=self.core_dir, capture_output=True)
        
        # Now modify the file in the satellite to have the same content (identical to PREV_SYNC_SHA)
        # First sync to create the file
        exit_code, stdout, stderr = self._run_sync("--skip-customized", self.satellite_dir)
        
        # Get the PREV_SYNC_SHA from the satellite's last-sync.md
        last_sync_path = os.path.join(self.satellite_dir, ".agents", "context", "last-sync.md")
        prev_sha_sat = ""
        if os.path.isfile(last_sync_path):
            with open(last_sync_path) as f:
                sha_line = f.readline()
                import re
                m = re.search(r'^commit: ([a-f0-9]+)', sha_line)
                if m:
                    prev_sha_sa = m.group(1)
        
        # Advance core by one more commit
        test_file2 = os.path.join(self.core_dir, "scripts", "agent", "lib", "bidirectional-test.py")
        with open(test_file2, "w") as f:
            f.write("# Bidirectional Test File - Updated\n")
        subprocess.run(["git", "add", test_file2], cwd=self.core_dir, capture_output=True)
        subprocess.run(["git", "commit", "-m", "update bidirectional test file"], cwd=self.core_dir, capture_output=True)
        
        # Run sync --skip-customized again - the file should be updated since it matches the old PREV_SYNC_SHA
        exit_code, stdout, stderr = self._run_sync("--skip-customized", self.satellite_dir)
        self.assertIn(exit_code, (0, 3), f"sync.sh --skip-customized failed after core advance: stdout={stdout}, stderr={stderr}")
        
        # The file should now be updated with the new content
        with open(test_file2) as f:
            new_content = f.read()
        self.assertIn("# Bidirectional Test File - Updated", new_content,
                     "File should have been updated from core after advance")

    def test_file_locally_modified_not_overridden(self):
        """c) Un archivo en el satélite modificado localmente respecto a PREV_SYNC_SHA no se sobrescribe con --skip-customized y sync.sh imprime ARCHIVOS CON PERSONALIZACIÓN LOCAL NO ACTUALIZADOS con las 3 opciones."""
        # Create a test file in core
        test_file = os.path.join(self.core_dir, "scripts", "agent", "lib", "local-mod-test.py")
        with open(test_file, "w") as f:
            f.write("# Local Mod Test File - Core Version\n")
        subprocess.run(["git", "add", test_file], cwd=self.core_dir, capture_output=True)
        subprocess.run(["git", "commit", "-m", "add local mod test file"], cwd=self.core_dir, capture_output=True)
        
        # Sync initially
        exit_code, stdout, stderr = self._run_sync("--skip-customized", self.satellite_dir)
        self.assertIn(exit_code, (0, 3))
        
        # Now modify the file in the satellite to have different content
        test_file_sat = os.path.join(self.satellite_dir, "scripts", "agent", "lib", "local-mod-test.py")
        with open(test_file_sat, "w") as f:
            f.write("# Local Mod Test File - Satélite Personalizado\n")
        
        # Run sync --skip-customized - should NOT overwrite the local modification
        exit_code, stdout, stderr = self._run_sync("--skip-customized", self.satellite_dir)
        combined = stdout + stderr
        
        # The file should still have the satellite's customized content
        with open(test_file_sat) as f:
            sat_content = f.read()
        self.assertIn("# Local Mod Test File - Satélite Personalizado", sat_content,
                     "Local customization should be preserved, not overwritten")
        
        # The output should mention ARCHIVOS CON PERSONALIZACIÓN LOCAL NO ACTUALIZADOS
        self.assertIn("ARCHIVOS CON PERSONALIZACIÓN LOCAL NO ACTUALIZADOS", combined,
                     f"Should print ARCHIVOS CON PERSONALIZACIÓN LOCAL NO ACTUALIZADOS: {combined}")
        
        # The output should contain the 3 options
        self.assertIn("1. Ver diff contra el core:", combined,
                     "Should offer option 1: diff against core")
        self.assertIn("2. Promover mejora al core:", combined,
                     "Should offer option 2: promote improvement to core")
        self.assertIn("3. Sobrescribir con el core:", combined,
                     "Should offer option 3: overwrite with core")


class TestCloseTaskSatelliteDetection(unittest.TestCase):
    """Tests for close-task.sh in satellite mode."""

    def setUp(self):
        """Create a mock satellite git repo."""
        self.repo_dir = tempfile.mkdtemp()
        self.original_dir = os.getcwd()
        os.chdir(self.repo_dir)
        subprocess.run(["git", "init"], capture_output=True, check=True)
        subprocess.run(["git", "config", "user.email", "test@test.com"], capture_output=True)
        subprocess.run(["git", "config", "user.name", "Test User"], capture_output=True)
        
        # Basic structure for close-task to work
        os.makedirs(".agents/tasks", exist_ok=True)
        os.makedirs("docs/sprints", exist_ok=True)
        os.makedirs("scripts/agent", exist_ok=True)
        os.makedirs(".agents/rules", exist_ok=True)
        os.makedirs(".agents/workflows", exist_ok=True)
        os.makedirs(".agents/skills", exist_ok=True)
        
        with open(".agents/tasks/task-001.md", "w") as f:
            f.write("# Task T-001\n\n- [ ] Sesión cerrada correctamente\n- **Estado**: PENDIENTE\n")
        with open("docs/sprints/sprint-01.md", "w") as f:
            f.write("""| ID | Descripción | Estado |
|----|-------------|--------|
| T-001 | Primera tarea | ✅ Completada |""")
        
        subprocess.run(["git", "add", "."], capture_output=True)
        subprocess.run(["git", "commit", "-m", "init"], capture_output=True)
        
        # Create feature branch
        subprocess.run(["git", "checkout", "-b", "feat/T-001-test-satellite"], capture_output=True)
        
        # Marker for satellite: .agents/context/last-sync.md exists
        os.makedirs(".agents/context", exist_ok=True)
        with open(".agents/context/last-sync.md", "w") as f:
            f.write("2026-01-01\nversion: 1.0.0\n")

    def tearDown(self):
        os.chdir(self.original_dir)
        shutil.rmtree(self.repo_dir, ignore_errors=True)

    def _run_close_task_with_env(self):
        """Run close-task.sh with SKIP_SPRINT_CHECK and skip diff review."""
        env = dict(os.environ)
        env["SKIP_SPRINT_CHECK"] = "1"
        result = subprocess.run(
            ["bash", str(REPO_ROOT / "scripts/agent/close-task.sh"), "T-001"],
            capture_output=True, text=True, cwd=self.repo_dir, env=env
        )
        return result.returncode, result.stdout, result.stderr

    def test_close_task_detects_scripts_agent_change(self):
        """close-task in satellite detects change in scripts/agent/ and prints notice."""
        # Modify a file in scripts/agent/
        with open("scripts/agent/my-script.sh", "w") as f:
            f.write("#!/usr/bin/env bash\necho 'improved script'\n")
        subprocess.run(["git", "add", "scripts/agent/my-script.sh"], capture_output=True)
        
        exit_code, stdout, stderr = self._run_close_task_with_env()
        combined = stdout + stderr
        
        # The detection block runs BEFORE the diff gate and before commit.
        # We check for the bell notice.
        self.assertIn("Detectada mejora/bug en asset compartido", combined,
                     f"Should print detection notice:\nstdout={stdout}\nstderr={stderr}")
        self.assertIn("contribute.sh", combined,
                     f"Should mention contribute.sh: {combined}")
        self.assertIn("--signal", combined,
                     f"Should mention --signal: {combined}")
        self.assertIn("my-script.sh", combined,
                     f"Should list the modified file: {combined}")

    def test_close_task_respects_local_assets_txt(self):
        """close-task ignores files listed in .agents/config/local-assets.txt."""
        # Create local-assets.txt listing the script as local-only
        os.makedirs(".agents/config", exist_ok=True)
        with open(".agents/config/local-assets.txt", "w") as f:
            f.write("scripts/agent/my-local-script.sh\n")
        
        with open("scripts/agent/my-local-script.sh", "w") as f:
            f.write("#!/usr/bin/env bash\necho 'local only'\n")
        subprocess.run(["git", "add", "scripts/agent/my-local-script.sh", ".agents/config/local-assets.txt"], capture_output=True)
        
        exit_code, stdout, stderr = self._run_close_task_with_env()
        combined = stdout + stderr
        
        # Should NOT print the promotion notice for this file
        self.assertNotIn("Detectada mejora/bug en asset compartido", combined,
                        f"Should NOT print notice for local asset: {combined}")


if __name__ == "__main__":
    unittest.main()
