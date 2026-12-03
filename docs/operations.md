# Operations

Commands assume the checkout is `~/.config/nix`. Installation and host repair
are covered by [bootstrap](cachyos-bootstrap.md); the
[software inventory](software.md) identifies each application's owner.

## Maintenance shell

Run `ahdg` for the interactive prompt. Use `help` to list commands, `help large`
for options, and `exit` or Ctrl+D to leave. The same commands work directly from
Zsh and Bash. Tab completes commands and options at the prompt. To try the
workspace version before switching Home Manager, run
`nix run path:.#ahdg` in the checkout.

```bash
ahdg disk --quick            # check free space without scanning files
ahdg disk                    # also measure home entries and system stores
ahdg disk ~/code --limit 10  # rank immediate entries, including hidden ones
ahdg disk ~/.var/app/io.github.trumank.CodeStudio/tmp
ahdg large ~/code --min-mib 256 --limit 10
ahdg clean                   # size each recognized user cache
ahdg clean --apply           # empty those cache directories
ahdg clean nix               # preview Nix garbage collection
ahdg clean pacman            # preview old pacman package archives
ahdg status                  # list failed user units
ahdg logs dms --lines 20     # latest DMS messages from this boot
ahdg verify --verbose
ahdg nixup --check
```

`disk` and `large` scan one filesystem per directory. If part of the tree is
unreadable, they show the available results and return a nonzero status.
`large` shows allocated space and file length separately and lists a hard-linked
file once. Btrfs
compression, shared extents and snapshots affect how directory sizes compare
with filesystem usage and how much space a deletion frees.

`clean` defaults to `cache`. The preview lists nonempty directories largest first.
It measures known browser, thumbnail, compiler and download caches under the
user cache directory, the npm content cache, and
known Code Studio build caches including `tmp/node-compile-cache`. Finish builds
and close the affected browsers before applying. Use `disk` and `large` to
inspect project trees, IDE history and other Code Studio temporary files.

`clean nix --apply` collects unreachable store paths and keeps all profile
generations. `clean pacman --apply` uses `paccache` from the desktop host's
`pacman-contrib` package with sudo and keeps the latest three cached versions
of each package. Each invocation applies
only the selected scope. `ahdg verify` uses the checkout's `setup --verify`,
and `ahdg nixup` forwards arguments to the regular updater.

## Updates

| Command | Effect |
| --- | --- |
| `nixup --check` | Fetch and preview published repository changes |
| `nixup` | Fast-forward to `origin/main`, apply committed locks and reconcile the active profile's host dependencies |
| `nixup --home` | Fast-forward and switch Home Manager only |
| `nixup --latest` | Refresh Nix inputs and asset locks, then switch Home Manager |
| `nixup --local` | Switch the current workspace, including untracked files |
| `sudo pacman -Syu` | Upgrade host repository packages |
| `paru -Sua` | Upgrade installed AUR packages |
| `flatpak --user update` | Upgrade user Flatpaks and runtimes |
| `mise self-update` | Upgrade the standalone mise binary |
| `mise upgrade --global` | Upgrade globally requested development tools |

Updating `nixup` modes refuse dirty or diverged checkouts and preserve the
active profile. `--local` accepts local edits and does not fetch. A normal
`nixup` uses the published locks; `--latest` leaves changed locks for review.
Host, Flatpak and mise upgrades are separate from that dependency refresh.

If `nixup` is not installed in the active generation:

```bash
nix run --impure ~/.config/nix#nixup -- --check
```

Refresh repository assets without switching:

```bash
cd ~/.config/nix
python3 tools/update-sources.py                      # all assets
python3 tools/update-sources.py --only zed-editor    # one asset
python3 tools/update-sources.py --flake              # assets and flake inputs
```

The updater discovers the requested releases, downloads and hashes artifacts,
checks GitHub digests when available, then evaluates the configuration before
publishing locks. A download or evaluation failure leaves the existing locks
untouched. Successful lock updates still need a build before publishing.
ChatGPT's mutable download can invalidate an old hash; refresh `chatgpt` or
use a retained store output. Code Studio has its own
[Flatpak manifest and rebuild command](../bootstrap/codestudio/README.md).

## Build, switch and verify

```bash
cd ~/.config/nix
nix fmt
nix develop -c python3 tools/check.py
nix flake check --no-build path:.
nix build --impure path:.#homeConfigurations.current.activationPackage
nixup --local
./setup --verify
```

The repository checks cover code formatting, documentation links, behavior
tests and the default profiles. Add `--build` to build all three profiles, or
`--package-tests` to run MDM package integration tests. The `path:` build
includes new workspace files and the current
account's local module. Building realizes Nix dependencies; activation also
provisions mise and starts user services. Run desktop verification again after
the next login or reboot to catch session and startup failures.

Direct profile switches:

```bash
home-manager switch --flake ~/.config/nix#current --impure
home-manager switch --flake ~/.config/nix#current-shell --impure
home-manager switch --flake ~/.config/nix#current-container --impure
```

If the Home Manager CLI is unavailable:

```bash
nix run --impure ~/.config/nix#home-manager -- \
  switch --flake ~/.config/nix#current -b pre-nix --impure
```

`setup --verify` uses the activated feature metadata under `~/.config/ahdg/`.
For detailed results or a specified deployment:

```bash
bootstrap/cachyos.sh verify --verbose
bootstrap/cachyos.sh verify shell
```

It reports undeclared or duplicate Flatpak installations without uninstalling
them. Check build downloads before starting a large update with
`nix build --dry-run --impure path:.#homeConfigurations.current.activationPackage`.

## Development tools

The shared writable environment uses these paths:

```text
~/.local/bin/mise
~/.config/mise/config.toml
~/.local/share/mise/
~/.cache/mise/
~/.local/state/mise/
```

Home Manager installs missing global tools before replacing the Nix profile.
The first migration merges missing managed-IDE tool declarations and initial
defaults, preserving an existing host config as `config.toml.pre-shared-mise`.
The marker `~/.local/state/mise/nix-bootstrap-v1` prevents later reimports.
Old private IDE installs remain available for recovery.

```bash
mise use --global node@latest pnpm@latest
mise upgrade --global opencode
mise use node@24                    # project version request
mise doctor
```

Fresh accounts request the latest Node, pnpm and OpenCode. Existing requests
remain unchanged. `latest` requests advance when upgraded; an exact version remains pinned.
Use `mise use` or `mise upgrade --bump` to change a request. Project versions
belong in `mise.toml` and, where needed, `mise.lock`. Restart IDEs after changing
their mounts or launcher environment. A Nix rollback does not restore mise
binaries or tool versions.

## Desktop recovery and settings

DMS and CopyQ run under `mango-session.target`. Mango imports its display
environment before starting the target and shared XDG autostart entries.
DMS uses the host executable, is kept running across Home Manager switches,
and adopts changed launch settings on its next restart.

```bash
systemctl --user status dms copyq
systemctl --user restart dms
journalctl --user -b -u dms -n 50
dex --autostart --dry-run --environment X-Mango
journalctl --user -b -t mango-autostart
```

Use the DMS unit for recovery so a second shell does not compete for its bus
name. Ordinary GUI applications use the XDG entries in `autostart.nix` and
`download-manager.nix`; add application startup there. Plasma reads them
natively and Mango uses dex.

Mango configuration uses native TOML (`config.toml` and its included files),
requiring the declared `mangowm-git` package. Activation validates the installed
configuration and treats parser warnings as failures, even with a zero exit
status. Legacy `.conf` files move to
`~/.local/state/mango/config-backups/` after validation so they cannot shadow
the TOML entrypoint.

If Mango was upgraded during the current session, activation keeps a temporary
legacy entrypoint for the old compositor and defers reloading. Log out and
back in to use the new compositor; the bridge expires with the old process.
`setup --verify` reports an outdated compositor or inactive Mango/DMS units.

KDE preferences remain writable. To capture supported GUI edits as future
machine defaults, preview and then import:

```bash
bootstrap/cachyos.sh pull-gui-config
bootstrap/cachyos.sh pull-gui-config --apply
```

Imports cover static Mango, Ghostty, KDE, Dolphin, Ark and Fcitx files.
KDE INI imports discard generated hashes, timestamps and recent-directory
history. Credentials, DMS colors, Rime user databases and IDE history stay local.

To restore bundled KDE defaults explicitly:

```bash
ahdg-kde-config reset dolphin       # also: ark, appearance, all
```

Backups go to `~/.local/state/ahdg/kde-config-backups/`. Ordinary switches seed
missing files and migrate old store links without overwriting existing regular
KDE preference files. See [themes](theme-stack.md) for explicit light/dark
changes and [IDE integration](ide-integration.md) for sandbox paths.

### Screenshots and OCR

Mango's screenshot keys invoke Mark Shot. Use `mark-shot --settings` for
preferences or `mark-shot --ocr` for recognition. Fresh accounts receive
writable `~/.config/mark-shot/config.toml`; an existing `config.json` remains
supported and writable. Defaults come from `home/files/mark-shot/config.toml`.

On first OCR use, download the PP-OCRv5 language model and ONNX inference
runtime from its setup panel. They live under `~/.local/share/mark-shot/models/`
and `~/.local/share/mark-shot/runtime/`; they are local downloads, outside the
Nix package. Mark Shot state is under `~/.local/state/mark-shot/`.

### Download Manager

Install the Mister Download Manager browser extension in Zen/Firefox or
Chromium. Nix registers installed native browsers at activation and MDM
refreshes its writable native-messaging manifests at startup. The Zen/Firefox
manifest is `~/.mozilla/native-messaging-hosts/com.misterdownloadmanager.host.json`.
Flatpak browsers cannot use this host integration.

MDM state is in `~/.local/share/misterdownloadmanager/`. Nix seeds media helper
choices once using profile paths for yt-dlp, ffmpeg and gallery-dl; later
choices in **Video helpers** remain writable. `Super+D` opens the existing GUI
through MDM's IPC. Its single `/startup` autostart entry starts the tray.
Upgrade the app through its asset lock and Home Manager.

## Development services

The upstream `dev-runtime` flake supplies the CLI, dashboard and user service.
Fresh workspaces seed New API and CLIProxy as enabled; later choices remain
in the local workspace.

| Item | Location |
| --- | --- |
| Management dashboard | `http://127.0.0.1:8318` |
| New API | `http://127.0.0.1:23000`, API path `/v1` |
| Workspace | `~/.local/state/dev-runtime/state.db` |
| New API data and logs | `~/.local/state/dev-runtime/new-api/` |

```bash
systemctl --user status dev-runtime podman.socket
journalctl --user -b -u dev-runtime
dev-runtime --json status
dev-runtime services enable new-api
dev-runtime diagnose new-api
dev-runtime logs new-api
```

Service images, ports, secrets and enabled state belong to the local SQLite
workspace. Use the dashboard or `config export --reveal`, `config save` and
`config apply SERVICE`. Saving and applying are separate steps. Keep exports
private because they can contain secrets.

For new image bytes under the configured tag:

```bash
dev-runtime services pull cliproxy
dev-runtime services restart cliproxy
dev-runtime services pull new-api
dev-runtime services restart new-api
```

A flake update does not replace image references saved in an existing
workspace. Change those in the service editor, then pull and apply.

Other service operations:

```bash
dev-runtime services enable playwright   # server at ws://127.0.0.1:3000/
dev-runtime services enable lightpanda   # CDP at ws://127.0.0.1:9222
dev-runtime services start postgres
dev-runtime pg database create my_service --generate-password
dev-runtime pg backup my_service --name before-change
dev-runtime nodes add --name office --stdin
dev-runtime nodes list
dev-runtime nodes apply NODE_ID          # or: direct
dev-runtime diagnose cliproxy
```

Use a Playwright client matching the installed server version. `enable`
persists autostart, `start` starts the current instance, and `disable` stops it
and removes autostart. User lingering controls startup before login:
`loginctl show-user "$USER" -p Linger`.

The user unit waits for NetworkManager and an IPv4 default route before
starting containers. If rootless Podman initialized its network too early,
inspect `podman unshare --rootless-netns ip -4 route`; stop the containers
sharing that network and restart them after connectivity is available.

## Backups and cleanup

Preserve the dev-runtime workspace, each service's data, wallet/auth state,
Rime user dictionaries and needed Flatpak homes separately from the repository.
For New API, stop the service, copy its data directory and privately preserve
the service configuration including `SESSION_SECRET`, then start it again.
A service JSON export is not a database backup.

```bash
bootstrap/cachyos.sh cleanup          # inspect safe host package removals
bootstrap/cachyos.sh cleanup --apply
home-manager generations             # inspect rollback generations
```

Host cleanup checks reverse dependencies. It retains host Fcitx, login Zsh and
DMS. Removing old Home Manager generations removes their rollback roots;
garbage collection can then delete the unreferenced store paths.

For system-wide performance history, the desktop bootstrap records Atop
samples every 10 seconds and retains seven daily logs:

```bash
bootstrap/cachyos.sh atop --apply
sudo atop -r /var/log/atop/atop_YYYYMMDD -b 15:30 -e 15:45
```

During playback, `m` shows memory, `d` disk, `n` network, `c` full commands,
and `t`/`T` move between samples. Logs are host state under `/var/log/atop/`.
