#!/usr/bin/env python3
"""Apply managed CopyQ options without rewriting unrelated Qt settings."""
import argparse
import json
import os
from pathlib import Path
import stat
import tempfile


def option_lines(text):
    in_options = False
    for line in text.splitlines(keepends=True):
        stripped = line.strip()
        if stripped.startswith('[') and stripped.endswith(']'):
            in_options = stripped == '[Options]'
        yield line, in_options


def has_legacy_style(text):
    return any(in_options and line.partition('=')[0].strip() == 'style'
               for line, in_options in option_lines(text) if '=' in line)


def rewrite_config(text, policy):
    newline = '\r\n' if '\r\n' in text else '\n'
    output = []
    pending = dict(policy)
    seen_options = False
    was_in_options = False

    def append(line):
        if output and not output[-1].endswith(('\n', '\r')):
            output[-1] += newline
        output.append(line)

    def append_pending():
        for key, value in pending.items():
            append(f'{key}={value}{newline}')
        pending.clear()

    for line, in_options in option_lines(text):
        if was_in_options and not in_options:
            append_pending()
        seen_options |= in_options
        was_in_options = in_options
        key, separator, _ = line.partition('=')
        key = key.strip()
        if in_options and separator:
            if key == 'style':
                continue
            if key in policy:
                if key in pending:
                    append(f'{key}={pending.pop(key)}{newline}')
                continue
        output.append(line)

    if not seen_options:
        append(f'[Options]{newline}')
    append_pending()
    return ''.join(output)


def update_config(path, policy):
    if path.exists():
        with path.open(newline='') as stream:
            text = stream.read()
    else:
        text = ''
    updated = rewrite_config(text, policy)
    if text == updated and not path.is_symlink():
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() and not path.is_symlink() else 0o600
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode='w', newline='', dir=path.parent, delete=False) as stream:
            temporary = Path(stream.name)
            stream.write(updated)
            os.fchmod(stream.fileno(), mode)
        os.replace(temporary, path)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('operation', choices=['needs-migration', 'apply'])
    parser.add_argument('config', type=Path)
    parser.add_argument('policy', type=Path, nargs='?')
    args = parser.parse_args()
    if args.operation == 'needs-migration':
        return 0 if args.config.exists() and has_legacy_style(args.config.read_text()) else 1
    if args.policy is None:
        parser.error('apply requires a JSON policy file')
    update_config(args.config, json.loads(args.policy.read_text()))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
