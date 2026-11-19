#!/usr/bin/env python3
"""Run Code Studio's shell launch path with isolated app resources."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]
APP_ID = "io.github.trumank.CodeStudio"


class CodeStudioLauncherTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="codestudio-launcher-test-")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.host = self.root / "host home"
        self.host.mkdir()
        self.private = self.host / ".var/app" / APP_ID
        shell = self.root / "zsh"
        shell.write_text('''#!/usr/bin/env python3
import json, os
print(json.dumps({name: os.environ.get(name) for name in
                  ("HOME", "CODEX_HOME", "MISE_DATA_DIR", "GIT_CONFIG_GLOBAL",
                   "VSCODE_IPC_HOOK_CLI", "VSCODE_CWD", "ELECTRON_RUN_AS_NODE")}))
''')
        shell.chmod(0o755)
        launcher = (REPO / "bootstrap/codestudio/code-studio-launcher").read_text()
        # Replace only sandbox resource locations; all launcher behavior runs.
        launcher = launcher.replace("/app/share/code-studio", str(REPO / "bootstrap/codestudio"))
        launcher = launcher.replace("/app/bin/zsh", str(shell))
        self.launcher = self.root / "code-studio"
        self.launcher.write_text(launcher)
        self.env = dict(os.environ, HOME=str(self.host), FLATPAK_ID=APP_ID)
        for name in tuple(self.env):
            if name.startswith("MISE_") or name in {
                "CODEX_HOME", "CODE_STUDIO_HOST_HOME", "GIT_CONFIG_GLOBAL",
                "GH_CONFIG_DIR", "CARGO_HOME", "RUSTUP_HOME",
            }:
                self.env.pop(name)

    def launch(self):
        result = subprocess.check_output(["bash", str(self.launcher), "--shell", "-c", ":"],
                                         env=self.env, text=True)
        return json.loads(result)

    def test_preserves_managed_codex_home_and_existing_state(self):
        codex = self.private / ".local/share/codex"
        codex.mkdir(parents=True)
        auth = codex / "auth.json"
        auth.write_text('{"account": "private"}')
        self.env["CODEX_HOME"] = str(codex)
        environment = self.launch()
        self.assertEqual(environment["CODEX_HOME"], str(codex))
        self.assertEqual(auth.read_text(), '{"account": "private"}')
        self.assertFalse((self.private / "home/.codex").exists())

    def test_standalone_default_uses_the_managed_private_state_directory(self):
        environment = self.launch()
        self.assertEqual(environment["CODEX_HOME"], str(self.private / ".local/share/codex"))
        self.assertEqual(environment["HOME"], str(self.private / "home"))
        self.assertEqual(environment["GIT_CONFIG_GLOBAL"], str(self.host / ".gitconfig"))
        self.assertTrue((self.private / ".local/share/codex").is_dir())

    def test_inherited_editor_environment_is_cleared(self):
        self.env.update(VSCODE_IPC_HOOK_CLI="old-editor", VSCODE_CWD="old-directory",
                        ELECTRON_RUN_AS_NODE="1")
        environment = self.launch()
        self.assertIsNone(environment["VSCODE_IPC_HOOK_CLI"])
        self.assertIsNone(environment["VSCODE_CWD"])
        self.assertIsNone(environment["ELECTRON_RUN_AS_NODE"])


if __name__ == "__main__":
    unittest.main()
