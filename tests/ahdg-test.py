#!/usr/bin/env python3
"""Exercise the public maintenance CLI with an isolated home and package tools."""

import json
import os
from pathlib import Path
import pty
import subprocess
import tempfile
import unittest


CLI = Path(__file__).resolve().parents[1] / "home/files/bin/ahdg"
STUDIO = ".var/app/io.github.trumank.CodeStudio"


class MaintenanceShellTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.home = self.root / "test home"
        self.home.mkdir()
        self.cache = self.home / "xdg cache"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.env = os.environ | {"HOME": str(self.home), "XDG_CACHE_HOME": str(self.cache), "LC_ALL": "C",
                                 "AHDG_NIX_REPO": str(self.root),
                                 "PATH": f"{self.bin}:{os.environ['PATH']}"}

    def cli(self, *args, check=True):
        return subprocess.run([CLI, *args], env=self.env, stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, check=check)

    def file(self, path, content=b"cache"):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
        return path

    def test_cache_preview_apply_and_retry(self):
        removable = [self.file(self.cache / "thumbnails/normal/preview.png", os.urandom(1024 ** 2)),
                     self.file(self.cache / "chromium/Profile 2/Code Cache/js/1"),
                     self.file(self.home / STUDIO / "cache/go-build/12/compiled"),
                     self.file(self.home / STUDIO / "tmp/node-compile-cache/version/id")]
        keep = [self.file(self.cache / "project/release.zip"),
                self.file(self.cache / "chromium/Profile 2/Preferences"),
                self.file(self.home / STUDIO / "tmp/work/main.rs"),
                self.file(self.home / STUDIO / "home/.codex/sessions/session"),
                self.file(self.home / ".cache/thumbnails/inactive-xdg-root"),
                self.file(self.root / "outside/private")]
        (self.cache / "thumbnails/linked-dir").symlink_to(self.root / "outside")
        (self.cache / "go-build").symlink_to(self.root / "outside")
        self.file(self.root / "outside/wheels/package")
        (self.cache / "pip").symlink_to(self.root / "outside")
        (self.cache / "electron").mkdir()

        report = self.cli("clean").stdout
        self.assertIn(str(self.cache / "thumbnails"), report.splitlines()[1])
        self.assertNotIn(str(self.cache / "electron"), report)
        self.assertIn("node-compile-cache", report)
        self.assertTrue(all(path.is_file() for path in removable + keep))
        self.assertNotEqual(self.cli("clean", "--a", check=False).returncode, 0)
        # Applying a reviewed cleanup should visit each cache once.
        du = self.bin / "du"
        du.write_text("#!/bin/sh\nexit 99\n")
        du.chmod(0o755)
        self.assertIn("cleared: 4", self.cli("clean", "--apply").stdout)
        self.assertIn("cleared: 0", self.cli("clean", "cache", "--apply").stdout)
        self.assertIn("No cache contents", self.cli("clean").stdout)
        self.assertTrue(all(not path.exists() for path in removable))
        self.assertTrue(all(path.is_file() for path in keep))
        self.assertTrue((self.root / "outside/wheels/package").is_file())
        self.assertTrue((self.cache / "thumbnails").is_dir())

    def test_rankings_use_allocated_space_and_handle_unusual_paths(self):
        project = self.home / "my project"
        payload = self.file(project / ".build/large\nfile", os.urandom(2 * 1024 ** 2))
        os.link(payload, payload.with_name("second name"))
        middle = self.file(project / "medium file", os.urandom(1024 ** 2))
        with (project / "sparse").open("wb") as stream:
            stream.truncate(1024 ** 3)
        self.file(self.root / "outside/unrelated", os.urandom(3 * 1024 ** 2))
        (project / "external").symlink_to(self.root / "outside")
        report = self.cli("large", project, "--min-mib", "1", "--limit", "2").stdout.splitlines()
        self.assertEqual(len(report), 3)
        self.assertIn(".build/", report[1])
        self.assertIn(str(middle), report[2])
        listing = self.cli("disk", project, "--limit", "1").stdout
        self.assertIn(str(project / ".build"), listing)
        self.assertNotIn(str(middle), listing)
        self.assertNotEqual(self.cli("large", "--limit", "0", check=False).returncode, 0)
        self.assertNotEqual(self.cli("disk", project / "absent", check=False).returncode, 0)

    def test_quick_disk_only_reads_capacity(self):
        du = self.bin / "du"
        du.write_text("#!/bin/sh\nexit 99\n")
        du.chmod(0o755)
        report = self.cli("disk", self.home, "--quick").stdout
        self.assertIn("Avail", report)
        self.assertNotIn("Largest entries", report)

    @unittest.skipIf(os.geteuid() == 0, "root can read all fixture directories")
    def test_unreadable_subtrees_still_report_accessible_files(self):
        sample = self.file(self.home / "sample", os.urandom(1024 ** 2))
        blocked = self.home / "private"
        blocked.mkdir(mode=0)
        self.addCleanup(blocked.chmod, 0o700)
        for command in (["disk"], ["large", "--min-mib", "1"]):
            with self.subTest(command=command):
                result = self.cli(*command, self.home, check=False)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(str(sample), result.stdout)
                self.assertIn("scan incomplete", result.stderr)

    def test_delegate_arguments_and_return_status(self):
        for tool in ("nixup", "nix", "paccache", "sudo", "setup", "journalctl", "systemctl"):
            stub = (self.root if tool == "setup" else self.bin) / tool
            stub.write_text("#!/usr/bin/env python3\nimport json, os, sys\n"
                            "print(json.dumps([os.path.basename(sys.argv[0]), *sys.argv[1:]]))\n"
                            "sys.exit(int(os.environ.get('STUB_EXIT', 0)))\n")
            stub.chmod(0o755)
        self.assertEqual(json.loads(self.cli("nixup", "--local").stdout), ["nixup", "--local"])
        self.assertEqual(json.loads(self.cli("verify", "--verbose").stdout),
                         ["setup", "--verify", "--verbose"])
        self.assertEqual(json.loads(self.cli("status").stdout), ["systemctl", "--user", "--no-pager", "--failed"])
        self.assertEqual(json.loads(self.cli("logs", "--system", "demo", "--lines", "3").stdout),
                         ["journalctl", "--system", "--no-pager", "--boot", "--lines=3", "--unit=demo"])
        gc = ["nix", "--extra-experimental-features", "nix-command", "store", "gc"]
        self.assertEqual(json.loads(self.cli("clean", "nix").stdout), [*gc, "--dry-run"])
        self.assertEqual(json.loads(self.cli("clean", "nix", "--apply").stdout), gc)
        self.assertEqual(json.loads(self.cli("clean", "pacman").stdout), ["paccache", "-d", "-k", "3"])
        prefix = ["sudo"] if os.geteuid() else []
        self.assertEqual(json.loads(self.cli("clean", "pacman", "--apply").stdout),
                         [*prefix, "paccache", "-r", "-k", "3"])
        self.env["STUB_EXIT"] = "17"
        self.assertEqual(self.cli("nixup", "--check", check=False).returncode, 17)

    def test_interactive_and_noninteractive_entry_points(self):
        self.assertIn("nixup", self.cli().stdout)
        self.assertIn('cmd "large"', self.cli("--usage").stdout)
        self.assertIn("[COMMAND]", self.cli("help", "help").stdout)
        self.assertNotEqual(self.cli("help", "clean", "--apply", check=False).returncode, 0)
        # Return a raw path with a space just as usage complete-word does.
        usage = self.bin / "usage"
        usage.write_text("#!/bin/sh\nprintf '%s\\n' 'two words/'\n")
        usage.chmod(0o755)
        project = self.home / "two words"
        project.mkdir()
        master, slave = pty.openpty()
        self.addCleanup(os.close, master)
        self.addCleanup(os.close, slave)
        with subprocess.Popen([CLI], cwd=self.home, env=self.env, stdin=slave, stdout=slave, stderr=slave) as proc:
            try:
                os.write(master, b"help large\ninvalid-command\ndisk 'two w\t --limit 1\nexit\n")
                self.assertEqual(proc.wait(timeout=8), 0)
                transcript = os.read(master, 16384).decode()
                self.assertIn("ahdg> ", transcript)
                self.assertIn("minimum allocated size", transcript)
                self.assertIn("invalid choice", transcript)
                self.assertIn(f"Largest entries in {project}", transcript)
            finally:
                if proc.poll() is None:
                    proc.kill()


if __name__ == "__main__":
    unittest.main()
