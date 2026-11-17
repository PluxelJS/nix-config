"""Materialize runtime links without touching regular user files."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]


class RuntimeMaterializationTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix='gui-runtime ')
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def materialize(self, files=(), dirs=()):
        expr = f'''
          let
            f = builtins.getFlake {json.dumps('path:' + str(REPO))};
            gui = import {REPO}/home/modules/gui/lib.nix {{ lib = f.inputs.nixpkgs.lib; }};
          in gui.materializeRuntimePaths {{
            files = builtins.fromJSON {json.dumps(json.dumps(list(map(str, files))))};
            dirs = builtins.fromJSON {json.dumps(json.dumps(list(map(str, dirs))))};
          }}
        '''
        script = subprocess.check_output(['nix', 'eval', '--impure', '--raw', '--expr', expr], text=True)
        subprocess.run(['bash', '-euc', script], check=True)

    def test_materializes_file_and_directory_links_and_preserves_sources(self):
        source = self.root / 'source.conf'
        source.write_text('retained setting\n')
        target = self.root / 'target.conf'
        target.symlink_to(source)
        source_dir = self.root / 'source-dir'
        source_dir.mkdir()
        (source_dir / 'data').write_text('retained data\n')
        target_dir = self.root / 'target-dir'
        target_dir.symlink_to(source_dir)
        self.materialize(files=[target], dirs=[target_dir])
        self.assertFalse(target.is_symlink())
        self.assertFalse(target_dir.is_symlink())
        self.assertEqual(target.read_text(), source.read_text())
        self.assertEqual((target_dir / 'data').read_text(), (source_dir / 'data').read_text())

    def test_regular_paths_under_symlinked_parent_are_never_removed(self):
        actual = self.root / 'actual-config'
        actual.mkdir()
        alias = self.root / 'config'
        alias.symlink_to(actual)
        target = alias / 'preferences.conf'
        target.write_text('user settings\n')
        directory = alias / 'theme'
        directory.mkdir()
        (directory / 'user-data').write_text('theme settings\n')
        before = target.stat().st_ino, directory.stat().st_ino
        self.materialize(files=[target], dirs=[directory])
        self.assertEqual((target.stat().st_ino, directory.stat().st_ino), before)
        self.assertEqual(target.read_text(), 'user settings\n')
        self.assertEqual((directory / 'user-data').read_text(), 'theme settings\n')

    def test_absent_paths_are_ignored(self):
        target = self.root / 'absent'
        self.materialize(files=[target], dirs=[target])
        self.assertFalse(target.exists())


if __name__ == '__main__':
    unittest.main()
