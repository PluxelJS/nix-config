#!/usr/bin/env python3
"""Share Codex configuration while keeping each IDE's sessions and login private."""

import argparse
from pathlib import Path


def present(path):
    return path.exists() or path.is_symlink()


def backup(path):
    candidate = path.with_name(path.name + ".app-private.bak")
    index = 0
    while present(candidate):
        index += 1
        candidate = path.with_name(path.name + f".app-private.bak.{index}")
    path.rename(candidate)


def retire_config(path, host_config):
    if not present(path):
        return
    if path.is_file() and (path.stat().st_size == 0 or path.read_bytes() == host_config.read_bytes()):
        path.unlink()
    else:
        backup(path)


def prepare_app(app_dir, host_config):
    target = app_dir / ".local/share/codex"
    # Do not follow a private-home link that accidentally points at host state.
    if app_dir.is_symlink() or not target.resolve().is_relative_to(app_dir.resolve()):
        raise ValueError(f"Codex state directory must be app-private: {target}")

    config = target / "config.toml"
    empty_target = not present(target) or (
        not target.is_symlink() and target.is_dir()
        and all(entry == config for entry in target.iterdir())
        and (not present(config) or (config.is_symlink() and config.readlink() == host_config))
    )
    if empty_target:
        for legacy in (app_dir / "home/.codex", app_dir / ".codex"):
            if (legacy.is_symlink() or not legacy.is_dir()
                    or not legacy.resolve().is_relative_to(app_dir.resolve())):
                continue
            # Keep SQLite databases, WAL files and open session paths in place.
            # The newer launcher reaches the same private state through this link.
            if target.exists():
                config.unlink(missing_ok=True)
                target.rmdir()
            target.parent.mkdir(parents=True, exist_ok=True)
            target.symlink_to(legacy, target_is_directory=True)
            break
    target.mkdir(parents=True, exist_ok=True, mode=0o700)

    if config.is_symlink() and config.readlink() == host_config:
        return
    retire_config(config, host_config)
    config.symlink_to(host_config)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("home", type=Path)
    args = parser.parse_args()
    host_config = args.home / ".codex/config.toml"
    for app_dir in sorted((args.home / ".var/app").glob("*")):
        if app_dir.is_dir() and (app_dir.name.startswith("com.jetbrains.")
                                 or app_dir.name == "io.github.trumank.CodeStudio"):
            prepare_app(app_dir, host_config)


if __name__ == "__main__":
    main()
