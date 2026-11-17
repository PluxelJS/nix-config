"""Keep CopyQ policy migrations confined to managed keys in [Options]."""
import importlib.util
from pathlib import Path
import stat
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('copyq_policy', REPO / 'home/files/gui/copyq-policy.py')
policy_tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(policy_tool)
POLICY = {'maxitems': '20000', 'check_clipboard': 'true'}


class CopyqPolicyTest(unittest.TestCase):
    def test_preserves_qt_values_comments_and_other_sections(self):
        text = ('; keep this comment\n[Options]\nstyle=Fusion\nmaxitems=100\n'
                'custom=@Variant(\\0\\0\\0%value)\n[Commands]\nstyle=command-style\n'
                'maxitems=command-value\n')
        result = policy_tool.rewrite_config(text, POLICY)
        self.assertEqual(result, ('; keep this comment\n[Options]\nmaxitems=20000\n'
                                  'custom=@Variant(\\0\\0\\0%value)\ncheck_clipboard=true\n'
                                  '[Commands]\nstyle=command-style\nmaxitems=command-value\n'))
        self.assertEqual(policy_tool.rewrite_config(result, POLICY), result)
        self.assertTrue(policy_tool.has_legacy_style(text))
        self.assertFalse(policy_tool.has_legacy_style(result))

    def test_adds_options_when_missing_and_handles_unterminated_last_line(self):
        for text in ['', '[Other]\nvalue=keep']:
            with self.subTest(text=text):
                result = policy_tool.rewrite_config(text, POLICY)
                self.assertTrue(result.endswith('[Options]\nmaxitems=20000\ncheck_clipboard=true\n'))
                self.assertEqual(policy_tool.rewrite_config(result, POLICY), result)
        self.assertEqual(policy_tool.rewrite_config('[Options]\nvalue=keep', POLICY),
                         '[Options]\nvalue=keep\nmaxitems=20000\ncheck_clipboard=true\n')

    def test_removes_duplicate_managed_keys_without_touching_unmanaged_keys(self):
        text = '[Options]\nmaxitems=10\nmaxitems=20\ncustom=keep\n[Other]\nx=1\n[Options]\nmaxitems=30\n'
        result = policy_tool.rewrite_config(text, POLICY)
        self.assertEqual(result.count('maxitems='), 1)
        self.assertIn('custom=keep\n', result)
        self.assertIn('[Other]\nx=1\n', result)
        self.assertEqual(policy_tool.rewrite_config(result, POLICY), result)

    def test_atomic_update_preserves_permissions_and_does_not_rewrite_unchanged_file(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / 'copyq.conf'
            path.write_text('[Options]\nstyle=Fusion\nmaxitems=100\n')
            path.chmod(0o640)
            policy_tool.update_config(path, POLICY)
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o640)
            self.assertFalse(policy_tool.has_legacy_style(path.read_text()))
            original_stat = path.stat()
            policy_tool.update_config(path, POLICY)
            self.assertEqual(path.stat().st_ino, original_stat.st_ino)
            self.assertEqual(path.stat().st_mtime_ns, original_stat.st_mtime_ns)
            self.assertEqual(list(path.parent.iterdir()), [path])

    def test_materializes_legacy_symlink_as_writable_config(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp) / 'immutable.conf'
            source.write_text('[Options]\nmaxitems=20000\ncheck_clipboard=true\n')
            source.chmod(0o444)
            path = Path(temp) / 'copyq.conf'
            path.symlink_to(source)
            policy_tool.update_config(path, POLICY)
            self.assertFalse(path.is_symlink())
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)
            self.assertEqual(stat.S_IMODE(source.stat().st_mode), 0o444)

    def test_preserves_crlf_in_actual_file(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / 'copyq.conf'
            path.write_bytes(b'[Options]\r\nstyle=Fusion\r\nother=keep\r\n')
            policy_tool.update_config(path, POLICY)
            self.assertEqual(path.read_bytes(),
                             b'[Options]\r\nother=keep\r\nmaxitems=20000\r\ncheck_clipboard=true\r\n')


if __name__ == '__main__':
    unittest.main()
