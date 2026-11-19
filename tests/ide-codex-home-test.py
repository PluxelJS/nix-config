#!/usr/bin/env python3
"""Codex home migration preserves logins, conflicts and private configuration."""

import importlib.util
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest


sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location(
    "codex_home", Path(__file__).resolve().parents[1] / "home/files/gui/ide-codex-home.py")
migration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(migration)


class CodexHomeTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="ide-codex-test-")
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.host = self.home / ".codex/config.toml"
        self.write(self.host, "host config\n")
        self.app = self.home / ".var/app/io.github.trumank.CodeStudio"
        self.target = self.app / ".local/share/codex"

    @staticmethod
    def write(path, text):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def prepare(self):
        migration.prepare_app(self.app, self.host)

    def test_either_legacy_location_reuses_private_state_without_moving_it(self):
        for name in [".codex", "home/.codex"]:
            with self.subTest(name=name):
                self.app = self.home / ("app-" + name.replace("/", "-"))
                self.target = self.app / ".local/share/codex"
                legacy = self.app / name
                self.write(legacy / "auth.json", "old login")
                self.prepare()
                self.prepare()
                self.assertEqual((self.target / "auth.json").read_text(), "old login")
                self.assertEqual((self.target / "config.toml").readlink(), self.host)
                self.assertTrue(self.target.samefile(legacy))
                self.assertFalse((self.host.parent / "auth.json").exists())

    def test_current_codestudio_home_is_preferred_and_other_history_is_preserved(self):
        self.write(self.app / ".codex/auth.json", "older login")
        self.write(self.app / "home/.codex/auth.json", "current login")
        self.prepare()
        self.assertEqual((self.target / "auth.json").read_text(), "current login")
        self.assertEqual((self.app / ".codex/auth.json").read_text(), "older login")

    def test_open_database_remains_writable_through_both_paths(self):
        legacy = self.app / "home/.codex"
        legacy.mkdir(parents=True)
        db = legacy / "state.sqlite"
        with sqlite3.connect(db) as connection:
            connection.execute("PRAGMA journal_mode=WAL")
            connection.execute("CREATE TABLE state (value TEXT)")
            connection.commit()
            inode = db.stat().st_ino
            self.prepare()
            connection.execute("INSERT INTO state VALUES ('existing process')")
            connection.commit()
            self.assertEqual(db.stat().st_ino, inode)
            with sqlite3.connect(self.target / "state.sqlite") as fresh:
                self.assertEqual(fresh.execute("SELECT value FROM state").fetchall(),
                                 [("existing process",)])

    def test_conflicting_state_stays_available_in_legacy_home(self):
        old = self.app / "home/.codex/auth.json"
        self.write(old, "legacy login")
        self.write(self.target / "auth.json", "current login")
        self.prepare()
        self.prepare()
        self.assertEqual(old.read_text(), "legacy login")
        self.assertEqual((self.target / "auth.json").read_text(), "current login")

    def test_private_config_and_existing_backup_are_preserved(self):
        config = self.target / "config.toml"
        self.write(config, "private config")
        self.write(config.with_name("config.toml.app-private.bak"), "previous backup")
        self.prepare()
        self.prepare()
        self.assertEqual(config.readlink(), self.host)
        self.assertEqual(config.with_name("config.toml.app-private.bak").read_text(), "previous backup")
        self.assertEqual(config.with_name("config.toml.app-private.bak.1").read_text(), "private config")

    def test_legacy_custom_config_is_backed_up_in_place(self):
        old = self.app / "home/.codex/config.toml"
        self.write(old, "legacy config")
        self.prepare()
        self.assertEqual(old.with_name("config.toml.app-private.bak").read_text(), "legacy config")
        self.assertEqual(self.host.read_text(), "host config\n")

    def test_legacy_symlink_never_moves_host_state(self):
        self.write(self.host.parent / "auth.json", "host login")
        self.app.mkdir(parents=True)
        (self.app / ".codex").symlink_to(self.host.parent)
        self.prepare()
        self.assertEqual((self.host.parent / "auth.json").read_text(), "host login")
        self.assertFalse((self.target / "auth.json").exists())

    def test_state_directory_symlink_is_rejected(self):
        self.target.parent.mkdir(parents=True)
        self.target.symlink_to(self.host.parent)
        with self.assertRaisesRegex(ValueError, "app-private"):
            self.prepare()
        self.assertEqual(self.host.read_text(), "host config\n")

    def test_legacy_parent_symlink_never_moves_host_state(self):
        self.write(self.host.parent / "auth.json", "host login")
        self.app.mkdir(parents=True)
        (self.app / "home").symlink_to(self.home)
        self.prepare()
        self.assertEqual((self.host.parent / "auth.json").read_text(), "host login")
        self.assertFalse((self.target / "auth.json").exists())

    def test_state_parent_symlink_is_rejected(self):
        outside = self.home / "external-data"
        outside.mkdir()
        (self.app / ".local").mkdir(parents=True)
        (self.app / ".local/share").symlink_to(outside)
        with self.assertRaisesRegex(ValueError, "app-private"):
            self.prepare()
        self.assertFalse((outside / "codex").exists())


if __name__ == "__main__":
    unittest.main()
