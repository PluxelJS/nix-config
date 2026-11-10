"""Validate native TOML and exercise startup with the installed Mango parser."""
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tempfile
import time
import tomllib
import types
import unittest


SOURCE = Path(__file__).resolve().parents[1] / "home/files/mango"


@unittest.skipUnless(shutil.which("mango"), "Mango is not installed")
class MangoConfigTest(unittest.TestCase):
    def test_legacy_entrypoint_expires_with_the_old_compositor(self):
        helper = SOURCE / "scripts/legacy-session-config.py"
        legacy = types.ModuleType("legacy_session_config")
        exec(compile(helper.read_text(), str(helper), "exec"), legacy.__dict__)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            backup = root / "backup"
            config = root / "mango"
            backup.mkdir()
            config.mkdir()
            (backup / "config.conf").write_text(
                "source=./env.conf\nsource=~/.config/mango/bindings.conf\n"
            )
            (backup / "env.conf").write_text("env=XDG_CURRENT_DESKTOP,mangowc\n")
            (backup / "bindings.conf").write_text("bind=SUPER,q,killclient\n")
            process = subprocess.Popen(["sleep", "60"])
            try:
                legacy.preserve_session(backup, config, process.pid, root)
                entrypoint = config / "config.conf"
                self.assertIn("bind=SUPER,q,killclient", entrypoint.read_text())
                self.assertNotIn("source=", entrypoint.read_text())
            finally:
                process.terminate()
                process.wait(timeout=5)
            self.assertTrue(entrypoint.is_symlink())
            self.assertFalse(entrypoint.exists())

    def test_all_files_are_valid_toml(self):
        for path in SOURCE.rglob("*.toml"):
            with self.subTest(path=path.name):
                tomllib.loads(path.read_text())

    def test_complete_config_has_no_errors_or_binding_conflicts(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "mango"
            shutil.copytree(SOURCE, root)
            result = subprocess.run(
                ["mango", "-p", "-c", str(root / "config.toml")],
                capture_output=True, text=True, timeout=15,
            )
            output = re.sub(r"\x1b\[[0-9;]*m", "", result.stdout + result.stderr)
            self.assertEqual(result.returncode, 0, output)
            # Mango can return zero even when it reports invalid config keys.
            self.assertNotRegex(output, r"\[(ERROR|WARN)\]")

    def test_headless_start_imports_environment_before_starting_dms(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            config = root / ".config/mango"
            shutil.copytree(SOURCE, config)
            legacy_entrypoint = config / "config.conf"
            legacy_entrypoint.symlink_to(
                "/proc/2147483647/root/run/user/1000/mango-upgrade-2147483647.conf"
            )
            log = root / "calls"
            environment = root / "session-environment"
            runtime = root / "runtime"
            runtime.mkdir(mode=0o700)
            for command in ("systemctl", "dbus-update-activation-environment"):
                stub = root / command
                stub.write_text(
                    "#!/bin/sh\n"
                    'printf "%s %s\\n" "${0##*/}" "$*" >> "$CALL_LOG"\n'
                )
                stub.chmod(0o755)
            entrypoint = root / "session-start"
            entrypoint.write_text(
                "#!/bin/sh\n"
                'printf "%s\\n" "$WAYLAND_DISPLAY" "$XDG_CURRENT_DESKTOP" '
                '"$MANGO_INSTANCE_SIGNATURE" > "$SESSION_ENVIRONMENT"\n'
                f"exec /bin/sh {shlex.quote(str(config / 'scripts/session-start.sh'))}\n"
            )
            entrypoint.chmod(0o755)
            # Run the real session script with mocked systemd/DBus. Hardware
            # helpers and application autostart must not touch the live desktop.
            dms = config / "dms.toml"
            dms.write_text(re.sub(
                r"exec_once = \[.*?\]",
                f"exec_once = ['{entrypoint}']",
                dms.read_text(), flags=re.S,
            ))
            (config / "startup.toml").write_text("[global]\n")
            env = os.environ | {
                "HOME": str(root),
                "PATH": f"{root}:/usr/bin:/bin",
                "XDG_CONFIG_HOME": str(root / ".config"),
                "XDG_RUNTIME_DIR": str(runtime),
                "XDG_CACHE_HOME": str(root / "cache"),
                "WLR_BACKENDS": "headless",
                "WLR_RENDERER": "pixman",
                "WLR_HEADLESS_OUTPUTS": "1",
                "WLR_XWAYLAND": "/bin/true",
                "CALL_LOG": str(log),
                "SESSION_ENVIRONMENT": str(environment),
            }
            for name in ("DISPLAY", "WAYLAND_DISPLAY", "MANGO_INSTANCE_SIGNATURE"):
                env.pop(name, None)
            process = subprocess.Popen(
                ["mango"],
                env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
            )
            try:
                deadline = time.monotonic() + 10
                while process.poll() is None and time.monotonic() < deadline:
                    if log.exists() and "restart xdg-desktop-portal.service" in log.read_text():
                        break
                    time.sleep(0.05)
                wtype = os.environ.get("MANGO_WTYPE") or shutil.which("wtype")
                if wtype and shutil.which("zenity") and environment.exists():
                    display, desktop, signature = environment.read_text().splitlines()
                    client_env = env | {
                        "WAYLAND_DISPLAY": display,
                        "MANGO_INSTANCE_SIGNATURE": signature,
                        "GDK_BACKEND": "wayland",
                        "DBUS_SESSION_BUS_ADDRESS": "unix:path=/nonexistent",
                    }
                    client = subprocess.Popen(
                        ["zenity", "--info", "--title=Mango shortcut test", "--text=Win+Q", "--timeout=8"],
                        env=client_env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                    )
                    try:
                        deadline = time.monotonic() + 5
                        while time.monotonic() < deadline:
                            focused = subprocess.run(
                                ["mmsg", "get", "focusing-client"], env=client_env,
                                capture_output=True, text=True, timeout=2,
                            )
                            if '"Mango shortcut test"' in focused.stdout:
                                break
                            time.sleep(0.05)
                        self.assertIn('"Mango shortcut test"', focused.stdout)
                        # Mango resolves bind names to physical XKB codes.
                        # wtype allocates wire codes from 1 (XKB code 9), so
                        # reserve 15 symbols to put q at the usual XKB code 24.
                        reserve_codes = [arg for i in range(1, 16) for arg in ("-p", f"F{i}")]
                        subprocess.run(
                            [wtype, *reserve_codes, "-M", "logo", "-k", "q", "-m", "logo"],
                            env=client_env, check=True, timeout=3,
                        )
                        client.wait(timeout=3)
                    finally:
                        if client.poll() is None:
                            client.terminate()
                            client.wait(timeout=3)
            finally:
                process.terminate()
                stdout, stderr = process.communicate(timeout=5)
            self.assertTrue(environment.exists(), stdout + stderr)
            self.assertFalse(legacy_entrypoint.is_symlink())
            display, desktop, signature = environment.read_text().splitlines()
            self.assertTrue(display.startswith("wayland-"))
            self.assertEqual(desktop, "mangowc")
            self.assertEqual(Path(signature).parent, runtime)
            calls = log.read_text().splitlines()
            imported = next(i for i, call in enumerate(calls)
                            if call.startswith("dbus-update-activation-environment --systemd PATH "))
            target = calls.index("systemctl --user start mango-session.target")
            dms_started = calls.index("systemctl --user start dms.service")
            self.assertLess(imported, target)
            self.assertLess(target, dms_started)


if __name__ == "__main__":
    unittest.main()
