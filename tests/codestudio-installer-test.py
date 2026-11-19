#!/usr/bin/env python3
"""Exercise manifest-driven SDK installation without changing any Flatpaks."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]


class CodeStudioInstallerTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="codestudio-installer-test-")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.calls = self.root / "calls.jsonl"
        mock = self.bin / "mock"
        mock.write_text('''#!/usr/bin/env python3
import json, os
from pathlib import Path
import sys
name = Path(sys.argv[0]).name
args = sys.argv[1:]
root = Path(os.environ["INSTALLER_TEST_ROOT"])
with (root / "calls.jsonl").open("a") as log:
    log.write(json.dumps([name] + args) + "\\n")
if name == "flatpak-builder" and args[0] == "--show-manifest":
    print(json.dumps({"id": "test.CodeStudio", "sdk": "test.Sdk",
                      "runtime": "test.Platform", "runtime-version": "26.08"}))
elif name == "flatpak" and args[:2] == ["--user", "info"]:
    sys.exit(0 if (root / args[2].replace("/", "_")).exists() else 1)
elif name == "flatpak" and args[:2] == ["--system", "info"]:
    sys.exit(0 if (root / ("system-" + args[2].replace("/", "_"))).exists() else 1)
elif name == "flatpak" and args[:2] == ["--user", "install"]:
    (root / args[-1].replace("/", "_")).touch()
elif name == "flatpak" and args[:2] == ["--user", "list"]:
    origin = os.environ.get("INSTALLER_TEST_ORIGIN", "")
    if origin:
        print("test.CodeStudio\\t" + origin)
''')
        mock.chmod(0o755)
        for command in ("flatpak", "flatpak-builder", "update-desktop-database"):
            (self.bin / command).symlink_to(mock)
        self.env = dict(os.environ, INSTALLER_TEST_ROOT=str(self.root),
                        HOME=str(self.root / "home"),
                        XDG_CACHE_HOME=str(self.root / "cache"),
                        XDG_DATA_HOME=str(self.root / "data"),
                        PATH=str(self.bin) + os.pathsep + os.environ["PATH"])

    def install(self):
        subprocess.run(["bash", str(REPO / "bootstrap/codestudio/install-code-studio.sh"),
                        str(REPO)], env=self.env, check=True, capture_output=True, text=True)
        return [json.loads(line) for line in self.calls.read_text().splitlines()]

    def test_installs_sdk_and_runtime_from_the_parsed_manifest(self):
        calls = self.install()
        self.assertIn(["flatpak", "--user", "install", "-y", "flathub", "test.Sdk//26.08"], calls)
        self.assertIn(["flatpak", "--user", "install", "-y", "flathub", "test.Platform//26.08"], calls)
        self.assertIn(["flatpak", "--user", "install", "-y", "--or-update",
                       "ahdg-code-studio", "test.CodeStudio"], calls)

        self.calls.unlink()
        calls = self.install()
        self.assertFalse(any(call[:6] == ["flatpak", "--user", "install", "-y", "flathub", "test.Sdk//26.08"]
                             for call in calls))

    def test_reinstalls_an_app_from_another_origin(self):
        self.env["INSTALLER_TEST_ORIGIN"] = "old-remote"
        calls = self.install()
        self.assertIn(["flatpak", "--user", "install", "-y", "--reinstall",
                       "ahdg-code-studio", "test.CodeStudio"], calls)

    def test_reuses_system_sdk_and_runtime(self):
        for ref in ["test.Sdk//26.08", "test.Platform//26.08"]:
            (self.root / ("system-" + ref.replace("/", "_"))).touch()
        calls = self.install()
        self.assertFalse(any(call[:5] == ["flatpak", "--user", "install", "-y", "flathub"]
                             for call in calls))
        self.assertIn(["flatpak", "--user", "install", "-y", "--or-update",
                       "ahdg-code-studio", "test.CodeStudio"], calls)


if __name__ == "__main__":
    unittest.main()
