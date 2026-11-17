#!/usr/bin/env python3
"""Run repository checks. Use `nix develop path:. -c python3 tools/check.py` for dependencies."""

import argparse
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
from urllib.parse import unquote, urlsplit


ROOT = Path(__file__).resolve().parents[1]


def source_files():
    result = subprocess.check_output(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"], cwd=ROOT)
    return sorted({Path(os.fsdecode(name)) for name in result.split(b"\0") if name
                   and (ROOT / os.fsdecode(name)).is_file()})


def check_links(files):
    missing = []
    for path in files:
        if path.suffix != ".md":
            continue
        for link in re.findall(r'\[[^\]]*\]\(<?([^\s)>]+)>?(?:\s+"[^"]*")?\)',
                               (ROOT / path).read_text()):
            url = urlsplit(link)
            if not url.scheme and not url.netloc and url.path:
                target = ROOT / path.parent / unquote(url.path)
                if not target.exists():
                    missing.append(f"{path}: {link}")
    for error in missing:
        print(f"Missing documentation target: {error}", file=sys.stderr)
    return not missing


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", action="store_true", help="also build all three shared Home Manager profiles")
    parser.add_argument("--package-tests", action="store_true", help="build MDM and run its CLI/browser-host integration tests")
    args = parser.parse_args()
    env = os.environ | {"PYTHONDONTWRITEBYTECODE": "1"}
    files = source_files()
    failures = []

    def run(label, command, **kwargs):
        print(f"\n{label}: {shlex.join(map(str, command))}", flush=True)
        result = subprocess.run(list(map(str, command)), cwd=ROOT, env=env, **kwargs)
        if result.returncode:
            failures.append(label)
        return result

    try:
        import tomlkit  # noqa: F401
    except ImportError:
        parser.error("tomlkit is required; run nix develop path:. -c python3 tools/check.py")

    run("Nix formatting", ["nixfmt", "--check", *[path for path in files if path.suffix == ".nix"]])
    shell_files = []
    for path in files:
        with (ROOT / path).open("rb") as stream:
            shebang = stream.readline(160).decode(errors="replace").strip()
        if shebang in {"#!/usr/bin/env bash", "#!/bin/bash", "#!/bin/sh", "#!/usr/bin/env sh"}:
            shell_files.append(path)
    run("ShellCheck", ["shellcheck", "--severity=warning", *shell_files])
    go_files = [path for path in files if path.suffix == ".go"]
    formatting = run("Go formatting", ["gofmt", "-l", *go_files], capture_output=True, text=True)
    if formatting.stdout:
        print(formatting.stdout, end="")
        failures.append("Go formatting")
    if not check_links(files):
        failures.append("Documentation links")

    if args.package_tests:
        package = run("MDM package", ["nix", "build", "--no-link", "--print-out-paths",
                                      "path:.#misterdownloadmanager"], capture_output=True, text=True)
        if package.returncode == 0:
            env["MDM_PACKAGE"] = package.stdout.strip()
        else:
            print(package.stderr, file=sys.stderr)

    for path in files:
        if path.parent == Path("tests") and path.name.endswith("-test.py"):
            run(str(path), [sys.executable, path])
        elif path.parent == Path("tests") and path.name.endswith("-test.sh"):
            run(str(path), ["bash", path])
    run("Go tests", ["go", "test", "./..."])
    run("Flake profiles", ["nix", "flake", "check", *( [] if args.build else ["--no-build"]), "path:."])
    if failures:
        print("\nFailed: " + ", ".join(dict.fromkeys(failures)), file=sys.stderr)
        return 1
    print("\nRepository checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
