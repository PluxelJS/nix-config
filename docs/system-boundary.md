# Configuration ownership

The host, Nix and applications own different parts of the workstation.
Use this table when deciding where a change belongs; the full application
list is in [software](software.md).

| Layer | Owns | Primary source |
| --- | --- | --- |
| CachyOS/Arch | Kernel, drivers, compositor, PipeWire, login/PAM, system DBus/PolicyKit, host packages and firewall | Host configuration; `bootstrap/cachyos.toml` selects required packages |
| Home Manager | Nix applications, shell policy, user units, desktop entries, MIME fallback, themes/fonts and input-method policy | `home/modules/`, `home/files/` |
| Mise | Shared development-tool binaries and version requests | Writable `~/.config/mise/config.toml`; project `mise.toml` |
| Flatpak | App runtimes, editor packages and private application state | Flathub or local Code Studio manifest; `~/.var/app/` |
| Applications/user | Identity, authentication, databases, history and GUI preferences | Writable files in the user's home |

## Managed policy and writable defaults

| Content | Behavior on a Home Manager switch |
| --- | --- |
| Zsh, Starship, Ghostty base config, Git policy, Mango config | Generated from repository sources |
| Fonts, theme/icon/cursor assets, fontconfig, Fcitx static config, Wanxiang baseline | Refreshed from the locked Nix closure |
| KDE `kdeglobals`, `kcminputrc`, `arkrc`, `dolphinrc`, `dolphinui.rc` | Seeded when missing; existing regular files preserved |
| GTK preferences | Seeded initially; the theme apply command refreshes toolkit/session values |
| Mark Shot TOML/legacy JSON preferences | Seeded when absent; existing files remain writable |
| Mise tool requests, MDM helper choices, dev-runtime enabled services | Seeded initially; later choices preserved |
| `~/.config/mimeapps.list` | Writable higher-priority user overrides; Nix supplies a fallback under `~/.local/share/applications/` |
| `~/.gitconfig` | Writable identity and local settings; activation adds the managed policy include and migrates known obsolete helpers |
| Ghostty `config-dankcolors` | Writable DMS output; only seeded when absent or replacing a store link |
| Rime build/sync/user databases | Preserved while the static scheme/model files are refreshed |
| Flatpak overrides for managed IDEs | Reapplied as writable regular files from Nix policy |

Use `pull-gui-config` to review and capture supported live GUI choices as
future-machine defaults. Use `ahdg-kde-config reset` for an explicit backed-up
restore. Details and commands are in [operations](operations.md).

## KDE and desktop session

The compositor and DMS executables come from the host. Home Manager owns the
Mango session target and DMS/CopyQ user units. Ordinary proxy, browser and MDM
startup uses shared XDG autostart files; Plasma reads them directly and Mango
runs dex after importing its session environment.

KDE applications, KDED, KIO/KService helpers, KWallet, the PolicyKit agent and
portal services come from one Nix closure. Pinned desktop entries and DBus/user
units select that closure even if equivalent Arch packages remain installed.
The Nix Plasma application menu is managed infrastructure; KDE appearance and
file-manager preferences remain writable.

GPU-facing applications use nixGL to access the host Mesa/EGL driver. Plugin
paths belong to the matching Nix Qt/KDE runtime. The host continues to supply
hardware, system services and session infrastructure.

LocalSend illustrates the split: Nix supplies the application and launchers;
bootstrap supplies the UFW application profile and TCP/UDP 53317 rules.
Atop stays a system service so boot-time and whole-system activity is recorded.

## Flatpak resources and shared tools

Desktop libraries in sandboxes need regular runtime copies of scanned assets:
fontconfig, GTK, icons/cursors, Plasma colors and Fcitx data. Activation
materializes the declared paths after linking the generation. Explicit
toolchain/config mounts can use store links when `/nix/store` is exposed.

Global Flatpak policy exposes selected desktop resources read-only, with
`mimeapps.list` writable so applications can share user MIME choices. Shared
writable CLI config and tool homes belong in app-specific IDE overrides.
Code Studio and managed JetBrains IDEs share host mise, Git and CLI settings,
while editor caches and workspace history stay private. See
[IDE integration](ide-integration.md).

## Adding software

Put base utilities and service dependencies in Nix modules; development tools
in mise requests; hardware/session dependencies in the bootstrap host lists;
desktop Flatpaks in `bootstrap/cachyos.toml`. Keep explicit AUR exceptions in
that file. `f`/`fix` uses Arch package lookup for missing host commands.

For every directly selected application, update [software.md](software.md)
with its purpose, source, configuration and update path. Keep secrets,
wallets, databases and personal application history out of the checkout.
