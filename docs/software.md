# Software inventory

This lists the applications and tools selected by this repository. Related
runtime dependencies share a row. Package versions come from the locks and
package managers, rather than a second version list in documentation.

## Installation and updates

| Source | Installed by | Updated by |
| --- | --- | --- |
| Nix | Home Manager switch | Refresh `flake.lock`, then switch |
| Asset | Nix package using `sources.json` | `python3 tools/update-sources.py --only NAME`, then switch |
| Mise | First Home Manager activation; later `mise use` | `mise self-update`; `mise upgrade --global` |
| Host | `setup`, from CachyOS/Arch repositories | `sudo pacman -Syu` |
| AUR | `setup`, using the explicit allowlist | `paru -Sua` |
| Flatpak | `setup --flatpaks`, from Flathub | `flatpak --user update` |
| Local Flatpak | `setup --flatpaks`, from the local Code Studio manifest | Refresh the manifest, then rebuild/install |

`nixup --latest` refreshes Nix inputs and assets together. It does not update
the host, Flathub apps, mise tools or an already running container. Normal
`setup` installs missing host packages; it is not a full system upgrade.

Configuration paths below are repository sources. `~` paths are writable local
settings or state unless stated otherwise.

## Shell and development tools

These tools are available in all three profiles unless a row says otherwise.

| Software | Purpose | Source | Configuration / local state |
| --- | --- | --- | --- |
| Zsh; autosuggestions, syntax highlighting, autopair, completions, fzf-tab, you-should-use | Interactive shell and completion | Nix; host Zsh remains the login shell | `home/modules/shell/zsh/`, `home/files/zsh/`; history in `~/.local/state/zsh/` |
| Starship | Prompt | Nix | `home/files/starship/starship.toml` |
| Atuin | Searchable local shell history | Nix | `home/modules/shell/atuin.nix`; local Atuin database, sync disabled |
| zmx | Keep terminal sessions running after disconnecting | Nix | [Attach and resume a session](shell-shortcuts.md#persistent-terminal-sessions) |
| fzf, fd, ripgrep | Fuzzy selection and file/content search | Nix | `home/modules/shell/fzf.nix`, zsh snippets |
| eza, bat, file, pandoc | Listings, text preview, file inspection, document conversion | Nix; `file` is desktop-only | `home/modules/shell/packages.nix`, `home/modules/git.nix`, GUI assets |
| Yazi | Terminal file manager and path picker (`yy`) | Nix; flavor is Asset `yazi-flavors` | `home/modules/shell/yazi.nix` |
| Zoxide | Directory jumping with `z` | Nix | `home/modules/shell/zoxide.nix`; local directory database |
| pay-respects, pkgfile | `f`/`fix` command repair and host package lookup | Nix helper; host `pkgfile` database | `home/modules/shell/pay-respects.nix`, `home/files/pay-respects/config.toml` |
| Git, delta | Version control and diff viewer | Nix | `home/modules/git.nix`; identity and extra settings in `~/.gitconfig` |
| git-credential-oauth; patched git-credential-libsecret | HTTPS OAuth and credential storage | Nix | `home/modules/git.nix`, `pkgs/git-credential-libsecret.nix`; [authentication](gh-auth.md) |
| GitHub CLI (`gh`) | Issues, pull requests and GitHub API | Nix | `home/modules/gh.nix`; writable `~/.config/gh/` |
| Micro | Default editor for shell/container profiles | Nix | `home/modules/xdg.nix`; user preferences remain local |
| agenix | Age secret tooling | Nix | No shared secrets declared; keys remain local |
| `ahdg`, `nixup`, `usage`, Home Manager | Workstation maintenance shell, updates and shell completions | Nix | [Maintenance commands](operations.md#maintenance-shell) |
| Mise | Shared development-tool manager | Mise standalone binary | `tools/mise-bootstrap.py`; writable `~/.config/mise/config.toml` |
| Node, pnpm | JavaScript runtime and package manager | Mise | Initial requests in `home/files/mise/config.toml`; projects use `mise.toml` |
| OpenCode | Coding TUI (`oc`, `Alt+A`) | Mise | `home/files/opencode/tui.json`; local provider/model config in `~/.config/opencode/` |
| dev-runtime | Podman service CLI and dashboard; desktop `devRuntime` feature | Nix input | `home/modules/dev-runtime.nix`; `~/.local/state/dev-runtime/` |
| n2n and LAN Web console | Optional EasyN2N-compatible virtual LAN | Nix, optional local module | `home/modules/n2n.nix`; [n2n guide](n2n.md) |

Mise seeds missing defaults once and preserves later user choices. Installing
an optional CLI manually does not make it repository-managed.

## Desktop applications and resources

These are selected by desktop features; shell/container deployments omit them.

| Software | Purpose | Source | Configuration / local state |
| --- | --- | --- | --- |
| Ghostty | Terminal | Nix | `home/files/ghostty/config`; DMS writes the local `config-dankcolors` overlay |
| Fastfetch | System summary | Nix | `home/files/fastfetch/` |
| Dolphin | File manager | Nix | `home/files/dolphin/` seeds; live preferences remain writable |
| Ark; 7z, unrar, unar, zip, unzip | Archive UI and format backends | Nix | `home/modules/gui/kde-runtime.nix`; `home/files/kde/arkrc` seed |
| Gear Lever | AppImage management, application menu entries and updates | Nix; imported AppImages update through Gear Lever | `home/modules/gui/desktop-apps.nix`; Nix supplies MIME defaults, imported apps and preferences remain local |
| Kate | Default text editor | Nix | User preferences remain local |
| KDED, KIO extras/FUSE, KService, KDE CLI tools, Plasma utilities | KDE application services and file integration | Nix | `home/modules/gui/kde-runtime.nix` |
| KWallet, KWalletManager, KDE PolicyKit agent | Wallet and desktop authentication | Nix | Local wallet; host supplies system PolicyKit/PAM |
| xdg-desktop-portal with GTK/KDE/wlr backends | File dialogs, settings and screen sharing | Nix | `home/modules/gui/portal.nix` |
| CopyQ | Clipboard history; 20,000 entries, no automatic expiry | Nix | `home/modules/gui/clipboard.nix`; `~/.config/copyq/` |
| SongRec | Song recognition | Nix | User settings; launcher opens without auto-recording |
| ChatGPT | OpenAI desktop application | Asset `chatgpt` | `pkgs/chatgpt.nix`; application login/state stays local |
| MeatShell | SSH/SFTP and terminal client | Asset `meatshell` | `pkgs/meatshell.nix`; application settings stay local |
| Zed | Native code editor | Asset `zed-editor` | `pkgs/zed-editor.nix`, GUI desktop module; `~/.config/zed/`, `~/.local/share/zed/` |
| Mark Shot | Screenshot annotation, OCR and recording | Asset `mark-shot` | `home/files/mark-shot/config.toml` seed; writable config and [first-use OCR downloads](operations.md#screenshots-and-ocr) |
| Mister Download Manager | Downloads, torrents, browser integration and MCP server | Asset `misterdownloadmanager` | `home/modules/gui/download-manager.nix`; `~/.local/share/misterdownloadmanager/` |
| yt-dlp, ffmpeg, gallery-dl | Download Manager media helpers | Nix | First-run helper paths are seeded; later choices stay in MDM |
| LocalSend | LAN file transfer | Nix; host UFW policy | `home/modules/gui/localsend.nix`, `bootstrap/ufw/localsend` |
| dex, wl-clipboard, libnotify | XDG autostart, Wayland clipboard and notifications | Nix | GUI autostart and Mango modules |
| Inter, Source Han Sans/Serif, Maple Mono NF CN, Noto Color Emoji | UI, CJK, monospace and emoji fonts | Nix | `home/modules/gui/fontconfig.nix` |
| TsangerJinKai | Custom font | Committed font file | `home/assets/fonts/custom/`; copied to `~/.local/share/fonts/custom/` |
| Catppuccin GTK/KDE, Darkly, Breeze, Papirus, Bibata | Toolkit themes, plugins, icons and cursor | Nix | `home/modules/gui/theme-*.nix`; [theme guide](theme-stack.md) |
| darkman | Optional scheduled light/dark mode | Nix, opt-in | `ahdg.theme.autoSwitch.enable`; `ahdg-theme` applies modes |
| Fcitx5/Rime configuration and themes | Input method policy | Nix config; host runtime | `home/files/fcitx5/`, `home/modules/gui/input-method.nix` |
| Wanxiang base and zh-Hans grammar | Rime scheme and language model | Assets `wanxiang-base`, `wanxiang-grammar` | Static baseline refreshed by Nix; user dictionaries/build/sync remain local |

GPU-facing Nix applications use the host Mesa/EGL stack through nixGL. App
files under `/nix/store` update through Nix; an application's built-in updater
cannot replace them.

## Host and AUR packages

The authoritative package lists are in
[`bootstrap/cachyos.toml`](../bootstrap/cachyos.toml). Desktop extras are
skipped by `--minimal`. Drivers and login infrastructure also come from the
original CachyOS installation.

| Software | Purpose | Source | Configuration / local state |
| --- | --- | --- | --- |
| Nix, paru, Zsh, pkgfile | Bootstrap, host package management and login shell | Host | `nix.conf`, bootstrap logic; pkgfile database on host |
| MangoWC (`mangowm-git`) | Wayland compositor; `mango`, `mmsg` | Explicit AUR package; TOML-capable build required | `home/files/mango/` and `home/modules/gui/mango.nix` |
| Dank Material Shell (`dms-shell`) | Mango shell, notifications and terminal colors | Host | Nix-managed `dms.service`; writable `~/.config/DankMaterialShell/` |
| Zen Browser (`zen-browser-bin`) | Default browser | Host | Host browser profile; Nix supplies defaults/autostart and MDM registration |
| Fcitx5, GTK/Qt integration, fcitx5-rime | Input method runtime | Host | Nix config/data above |
| GTK 3, appindicator libraries, Python, wlr-randr, DBus | Desktop/session support | Host | System configuration and Nix session scripts |
| Flatpak, flatpak-builder, desktop-file-utils | Application sandboxing and local package builds | Host | Nix overrides; local Flatpak installations |
| Atop | System/process recorder every 10 seconds, seven daily logs | Host | `bootstrap/atop/default`; `/var/log/atop/` |
| UFW | LocalSend TCP/UDP 53317 policy | Host | `bootstrap/ufw/localsend`; `bootstrap/cachyos.sh firewall` |
| Podman, Podman Desktop | Rootless containers and GUI | Host | `home/modules/podman/`; dev-runtime workspace and Podman storage |
| Steam, MangoHud, Protontricks | Games and compatibility tools | Host | Local game/prefix state; `home/files/bin/protontricks-launch-mangohud` |
| OpenRazer daemon/DKMS/Python, Polychromatic | Razer hardware support and GUI | Host; Polychromatic from AUR | Local hardware preferences; `openrazer` group |
| CachyOS kernel headers, base-devel, libcap-ng | DKMS/build/runtime dependencies | Host | Host kernel/package policy |
| Clash Party | Proxy GUI | AUR `clash-party-bin` | Local profiles; Nix owns its XDG autostart entries |
| WPS Office, MIME integration, Chinese UI | Office applications and file associations | AUR `wps-office-cn`, `wps-office-mime-cn`, `wps-office-mui-zh-cn` | Local WPS settings/documents |
| Baloo | KDE file indexing | Host extra | Local index/preferences |
| Blueman | Bluetooth GUI | Host extra | Host Bluetooth pairing/state |
| EasyEffects | Audio processing | Host extra | Local presets |
| Flatseal | Flatpak permissions GUI | Host extra | Nix-managed overrides are reapplied on switch |
| pavucontrol | Audio routing GUI | Host extra | Host PipeWire/PulseAudio state |

Wine is used by Code Studio's host bridge when installed; this repository
does not install Wine. Cachy-Update remains the host's update notifier; Nix
suppresses the duplicate Shelly notification entry.

## Flatpak applications

`setup --flatpaks` installs the declared apps into the user installation.
Each app's settings, cache and data live under `~/.var/app/APP_ID/`.
Nix supplies shared desktop resources and the IDE overrides described in
[IDE integration](ide-integration.md).

| Application | Purpose | Source / app ID | Configuration |
| --- | --- | --- | --- |
| Keyguard | Password manager | Flatpak `com.artemchep.keyguard` | App-private settings and vault login |
| Discord | Chat | Flatpak `com.discordapp.Discord` | App-private |
| Pinta | Image editor | Flatpak `com.github.PintaProject.Pinta` | App-private |
| PDF Arranger | PDF page editing | Flatpak `com.github.jeromerobert.pdfarranger` | App-private |
| CLion | C/C++ IDE | Flatpak `com.jetbrains.CLion` | Managed IDE defaults, then app-private preferences |
| RustRover | Rust IDE | Flatpak `com.jetbrains.RustRover` | Managed IDE defaults, then app-private preferences |
| OBS Studio | Recording and streaming | Flatpak `com.obsproject.Studio` | App-private scenes/profiles |
| QQ | Messaging | Flatpak `com.qq.QQ` | App-private |
| RustDesk | Remote desktop | Flatpak `com.rustdesk.RustDesk` | App-private |
| TeamSpeak 3 | Voice chat | Flatpak `com.teamspeak.TeamSpeak3` | App-private |
| WeChat | Messaging | Flatpak `com.tencent.WeChat` | App-private |
| Tencent Meeting | Video meetings | Flatpak `com.tencent.wemeet` | App-private |
| Thincast Client | Remote desktop client | Flatpak `com.thincast.client` | App-private |
| Warehouse | Flatpak management GUI | Flatpak `io.github.flattool.Warehouse` | App-private |
| Mission Center | System monitor | Flatpak `io.missioncenter.MissionCenter` | App-private |
| GNOME Boxes | Virtual machines | Flatpak `org.gnome.Boxes` | App-private VM state |
| Disk Usage Analyzer | Disk usage inspection | Flatpak `org.gnome.baobab` | App-private |
| Image Viewer | Image viewing | Flatpak `org.gnome.eog` | App-private |
| Thunderbird ESR | Mail | Flatpak `org.mozilla.thunderbird_esr` | App-private mail/accounts |
| Telegram | Messaging | Flatpak `org.telegram.desktop` | App-private |
| Code Studio | Local VS Code package | Local Flatpak `io.github.trumank.CodeStudio` | [`bootstrap/codestudio/`](../bootstrap/codestudio/README.md); private editor state and shared host tools |

Application login and data are never copied from the repository. Installing a
Flatpak does not migrate an existing installation's private data or remove
undeclared apps; verification reports duplicates and undeclared installations.
