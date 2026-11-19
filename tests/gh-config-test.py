#!/usr/bin/env python3
"""Exercise writable gh settings and editors containing shell/YAML punctuation."""

import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]


class GhConfigTest(unittest.TestCase):
    def test_editor_round_trip_preserves_existing_settings_and_login(self):
        editors = ["micro", "sh -c 'printf \"a|b&c: #x\"'", r"/tmp/my\ editor --flag&value"]
        with tempfile.TemporaryDirectory(prefix="gh-config-test-") as temp:
            homes = [Path(temp) / str(index) for index in range(len(editors))]
            configurations = " ".join(
                f'''(flake.lib.mkHomeConfiguration {{
                  profile = "container";
                  username = "gh-test";
                  homeDirectory = {json.dumps(str(home))};
                  extraModules = [ {{ home.sessionVariables.EDITOR = {json.dumps(editor)}; }} ];
                }}).config.home.activation.initializeGhConfig.data'''
                for home, editor in zip(homes, editors))
            expr = f'''let flake = builtins.getFlake {json.dumps("path:" + str(REPO))};
                       in [ {configurations} ]'''
            scripts = json.loads(subprocess.check_output(
                ["nix", "eval", "--impure", "--json", "--expr", expr], text=True))
            for home, editor, script in zip(homes, editors, scripts):
                with self.subTest(editor=editor):
                    directory = home / ".config/gh"
                    directory.mkdir(parents=True)
                    config = directory / "config.yml"
                    config.write_text("prompt: disabled\ncustom_key: keep\neditor: old\n")
                    login = directory / "hosts.yml"
                    login.write_text("example.invalid:\n  user: test\n")
                    for _ in range(2):
                        subprocess.run(["bash", "-euc", script], check=True,
                                       capture_output=True, text=True)
                    env = os.environ | {"GH_CONFIG_DIR": str(directory)}
                    value = subprocess.check_output(["gh", "config", "get", "editor"],
                                                    env=env, text=True).rstrip("\n")
                    self.assertEqual(value, editor)
                    self.assertIn("prompt: disabled", config.read_text())
                    self.assertIn("custom_key: keep", config.read_text())
                    self.assertIn("example.invalid:", login.read_text())
                    self.assertIn("user: test", login.read_text())
                    self.assertEqual(config.stat().st_mode & 0o777, 0o600)


if __name__ == "__main__":
    unittest.main()
