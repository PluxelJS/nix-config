# Code Studio environment

The host session supplies desktop identity, display, theme, input-method and
locale values. The global Flatpak override exposes selected desktop resources
read-only, plus writable MIME overrides. Code Studio's
launcher then assigns private writable homes and app-specific Electron values.

## Paths and variables

| Values | Source |
| --- | --- |
| Desktop/session, `WAYLAND_DISPLAY`, locale, theme/input variables | Host session, inherited through Flatpak where allowed |
| `HOME`, writable `XDG_*_HOME`, `TMPDIR` | Code Studio private home/cache/tmp paths |
| `CODE_STUDIO_HOST_HOME` | Original host home, retained by the launcher |
| `GIT_CONFIG_GLOBAL`, `GH_CONFIG_DIR` | Host Git and writable GitHub CLI settings |
| `MISE_CONFIG_DIR`, `MISE_DATA_DIR`, `MISE_CACHE_DIR`, `MISE_STATE_DIR` | Shared host mise installation |
| `CARGO_HOME`, `RUSTUP_HOME` | Shared host tool homes; build output stays app-private |
| `CODEX_HOME` | Home Manager-selected app-private state path, with shared config link |
| `GNUPGHOME`, `GIT_SSH_COMMAND` | App-private GnuPG/SSH state |
| `SHELL`, `ZDOTDIR` | Packaged Zsh and private shell config |
| `ELECTRON_OZONE_PLATFORM_HINT` | `wayland`, local to this app |

Flatpak rewrites variables including PATH and XDG homes for sandbox operation;
the launcher preserves Home Manager's tool PATH while establishing the editor
home. Consult the [Flatpak command reference](https://docs.flatpak.org/en/latest/flatpak-command-reference.html)
for platform behavior. Inspect selected effective values with the
[`--print-code-studio-env` diagnostic](README.md#diagnostics).

## Desktop resource bridge

`home/modules/gui/flatpak-desktop-resources.nix` declares the allowlist for
GTK/KDE settings, Fcitx, fonts, icons, themes, color schemes and sounds.
The global override mounts these read-only, and Home Manager links them into
Code Studio's private lookup paths. Scanned assets are regular runtime copies
so toolkit discovery works inside Flatpak.

Private-home links grant no new filesystem access. Projects and writable
tool/config directories use separate app-specific mounts. Keep writable
developer state out of the global override; the complete declared paths and
permissions live in `home/modules/gui/ide-flatpaks/`.

Git/GitHub links cover processes that discard the launcher environment.
Existing private config is preserved as `.app-private.bak` before linking.
Codex's shared config lives on the host while session/auth/database state
stays app-private. Editor caches, extensions, workspace history, SSH/GnuPG
and package-manager fallback state also stay private.

See [IDE integration](../../docs/ide-integration.md) for the common ownership
rules and [the package README](README.md) for build and diagnostic commands.
