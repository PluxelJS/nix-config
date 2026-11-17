# Bootstrap implementation

Use the root [`setup`](../setup) entrypoint for installation. The
[bootstrap guide](../docs/cachyos-bootstrap.md) documents profiles, options
and host-repair commands.

| File | Role |
| --- | --- |
| `install.sh` | Remote installer: obtain Git/checkout, then execute `setup` |
| `cachyos.sh` | Shell entrypoint for the committed binary |
| `bin/cachyos-bootstrap` | Linux amd64 binary usable before Go/Nix is installed |
| [`../profiles.json`](../profiles.json) | Profile names, outputs and default features shared with Nix |
| `cachyos.toml` | Host packages, AUR exceptions, groups, browser and Flatpak selection |
| `ufw/`, `atop/` | Host firewall and performance-recorder policy files |
| [`codestudio/`](codestudio/README.md) | Local Code Studio Flatpak sources and installer |
| [`../tools/cachyos-bootstrap/`](../tools/cachyos-bootstrap/) | Go source and tests |

Rebuild the committed binary after Go source or dependency changes:

```bash
go test ./tools/cachyos-bootstrap
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
  go build -trimpath -ldflags='-s -w' \
  -o bootstrap/bin/cachyos-bootstrap ./tools/cachyos-bootstrap
```

Nix's development shell supplies the repository check tools:

```bash
nix develop -c python3 tools/check.py
```

`pull-gui-config` imports only whitelisted static files and previews changes
before `--apply`. Keep credentials and runtime databases outside the import
list. Package cleanup checks reverse dependencies before removal.
