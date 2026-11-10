#!/usr/bin/env python3
"""Keep a pre-TOML compositor usable until it exits during configuration migration."""
from pathlib import Path
import os
import sys


def flatten(path, root, seen=()):
    path = path.resolve()
    if path in seen:
        raise ValueError(f"recursive Mango include: {path}")
    lines = []
    for line in path.read_text().splitlines():
        key, separator, value = line.partition("=")
        if separator and key.strip() in ("source", "source_optional"):
            value = value.strip()
            if value.startswith("~/.config/mango/"):
                included = root / value.removeprefix("~/.config/mango/")
            elif value.startswith("./"):
                included = root / value[2:]
            else:
                included = Path(value).expanduser()
            if key.strip() == "source_optional" and not included.exists():
                continue
            lines.append(flatten(included, root, (*seen, path)))
        else:
            lines.append(line)
    return "\n".join(lines) + "\n"


def preserve_session(backup, config_dir, pid, runtime_dir):
    runtime = runtime_dir / f"mango-upgrade-{pid}.conf"
    runtime.write_text("# Temporary configuration for the running Mango session.\n" +
                       flatten(backup / "config.conf", backup))
    runtime.chmod(0o600)
    # access(F_OK) follows symlinks. After this PID exits, Mango ignores this
    # dangling entrypoint and loads config.toml, even before cleanup runs.
    temporary = config_dir / "config.conf.upgrade"
    temporary.unlink(missing_ok=True)
    temporary.symlink_to(f"/proc/{pid}/root{runtime}")
    os.replace(temporary, config_dir / "config.conf")


if __name__ == "__main__":
    backup, config_dir, pid, runtime_dir = sys.argv[1:]
    preserve_session(Path(backup), Path(config_dir), int(pid), Path(runtime_dir))
