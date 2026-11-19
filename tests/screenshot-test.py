"""Check native Mark Shot launch flags and preserve writable preferences."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]


class ScreenshotLauncherTest(unittest.TestCase):
    def test_all_mango_capture_bindings_use_native_tool_names(self):
        with tempfile.TemporaryDirectory(prefix='screenshot launcher ') as temporary:
            fake = Path(temporary) / 'mark-shot'
            fake.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
            fake.chmod(0o755)
            env = os.environ | {'PATH': temporary + os.pathsep + os.environ['PATH']}
            cases = {
                ('region', 'clip'): ['--default-tool', 'selection'],
                ('region', 'annotate'): ['--default-tool', 'pen'],
                ('screen', 'annotate'): ['--fullscreen', '--fullscreen-default-tool', 'pen'],
            }
            for arguments, expected in cases.items():
                with self.subTest(arguments=arguments):
                    result = subprocess.check_output(
                        ['sh', REPO / 'home/files/mango/scripts/screenshot.sh', *arguments],
                        env=env, text=True)
                    self.assertEqual(result.splitlines(), expected)


class ScreenshotPreferencesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temporary = tempfile.TemporaryDirectory(prefix='screenshot preferences ')
        cls.addClassCleanup(temporary.cleanup)
        cls.root = Path(temporary.name)
        cls.config_home = cls.root / 'config'
        expr = f'''
          let
            f = builtins.getFlake {json.dumps('path:' + str(REPO))};
            h = f.inputs.home-manager.lib.homeManagerConfiguration {{
              pkgs = f.homeConfigurations.current.pkgs;
              modules = [
                {REPO}/home/modules/gui/screenshot.nix
                ({{ lib, ... }}: {{
                  options.ahdg.features.gui = lib.mkEnableOption "test GUI";
                  config = {{
                    ahdg.features.gui = true;
                    home.username = "test";
                    home.homeDirectory = {json.dumps(str(cls.root))};
                    home.stateVersion = "24.11";
                    xdg.configHome = {json.dumps(str(cls.config_home))};
                  }};
                }})
              ];
            }};
          in h.config.home.activation.seedMarkShotConfig.data
        '''
        cls.script = subprocess.check_output(['nix', 'eval', '--impure', '--raw', '--expr', expr], text=True)

    def setUp(self):
        shutil.rmtree(self.config_home, ignore_errors=True)
        self.directory = self.config_home / 'mark-shot'
        self.directory.mkdir(parents=True)
        self.toml = self.directory / 'config.toml'
        self.legacy = self.directory / 'config.json'

    def activate(self):
        subprocess.run(['bash', '-euc', self.script], check=True)

    def test_first_activation_seeds_native_config_without_resetting_user_changes(self):
        self.activate()
        self.assertFalse(self.toml.is_symlink())
        self.assertIn('default_tool = "selection"', self.toml.read_text())
        self.toml.write_text('[ui]\ntheme = "dark"\n')
        self.activate()
        self.assertEqual(self.toml.read_text(), '[ui]\ntheme = "dark"\n')

    def test_keeps_legacy_json_preferences_instead_of_shadowing_them(self):
        self.legacy.write_text('{"annotation":{"defaultColor":"#123456"}}\n')
        self.activate()
        self.assertFalse(self.toml.exists())
        self.assertEqual(json.loads(self.legacy.read_text())['annotation']['defaultColor'], '#123456')

    def test_legacy_config_link_becomes_a_writable_regular_file(self):
        source = self.root / 'old-config.json'
        source.write_text('{"annotation":{"defaultColor":"#123456"}}\n')
        source.chmod(0o444)
        self.legacy.symlink_to(source)
        self.activate()
        self.assertFalse(self.legacy.is_symlink())
        self.assertTrue(self.legacy.stat().st_mode & 0o200)
        self.assertEqual(self.legacy.read_text(), source.read_text())
        self.assertFalse(self.toml.exists())


if __name__ == '__main__':
    unittest.main()
