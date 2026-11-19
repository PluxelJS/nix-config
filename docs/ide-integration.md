# IDE integration

Zed is a native Nix package. Code Studio is a local Flatpak; installed
`com.jetbrains.*` Flatpaks receive shared host-tool integration. Package
selection is in [software](software.md), and Code Studio's build/diagnostic
commands are in its [package README](../bootstrap/codestudio/README.md).

## Shared host tools and private editor state

| Content | Canonical location / policy |
| --- | --- |
| Projects | Host `~/code`; Code Studio normalizes its private-home convenience link to the host path |
| Mise binary, config, installs, cache and state | Shared host paths, selected by `MISE_*_DIR`; shims are on non-interactive PATH too |
| Cargo/Rustup and other configured tool homes | Shared host directories; Cargo build output remains app-private |
| Git policy and identity | Host `~/.config/git/` and `~/.gitconfig`, read-only in the sandbox |
| GitHub CLI settings/login | Writable host `~/.config/gh/` |
| CLI configuration | App-specific writable mounts for host `.codex`, `.claude`, OpenCode and the other declared CLI homes |
| Editor settings, extensions, caches, history and workspace recovery | App-private `~/.var/app/APP_ID/` |
| Codex session/auth/database state | App-private `.local/share/codex`; its `config.toml` links to host `~/.codex/config.toml` |
| Fonts, themes, toolkit/input resources | Read-only host desktop bridge; regular runtime copies for scanned assets |

Existing Codex state stays in its private directory; the canonical path links to
it so activation can preserve open databases and sessions. Code Studio's old
`home/.codex` takes precedence over `.codex` when both exist. An already populated
canonical directory remains authoritative; other private homes stay available
for recovery and are not merged.

The declared filesystem and PATH lists are in
`home/modules/gui/ide-flatpaks/lib.nix`. Sharing a tool directory does not
install its tool: mise/project declarations and user installs still select
the binaries. Use `mise doctor` and the IDE's extension logs when terminal
commands work but language servers or MCP subprocesses cannot find Node.

`GIT_CONFIG_GLOBAL` and `GH_CONFIG_DIR` select the host settings. Code Studio
also receives private-home links for `.gitconfig`, `.config/git` and
`.config/gh`, covering extensions that launch with only `HOME`. Existing
private files are backed up as `.app-private.bak`; activation stops if both
the private file and its backup already exist.

Edit global Git settings on the host. Restart the editor after Flatpak mount
changes or an atomic replacement of host `.gitconfig`. Mount whole writable
CLI config directories so applications can save with atomic rename.

## Code Studio

The launcher uses `~/.var/app/io.github.trumank.CodeStudio/home` as `HOME` and
keeps editor state there. Host `~/code` and Downloads are linked for convenient
access. Open projects using their host path to avoid duplicate recent-workspace
entries.

Home Manager supplies a `docker` command backed by the host rootless Podman
socket for Dev Containers. `gio trash` delegates to host GIO so project files
reach the host Trash. The Wine bridge runs host Wine with an app-private
prefix; Wine must already be installed. These bridges are declared in
`ide-flatpaks/codestudio.nix`.

Code Studio is Wayland-only. Its package seeds missing editor defaults and
provides the private shell startup files. Its launcher preserves shared mise
paths even for login-shell probes that pass only `HOME`.

## JetBrains

Activation discovers installed `com.jetbrains.*` apps and uses each product's
`product-info.json` to prepare versioned config directories. It seeds Maple
Mono editor/console/terminal fonts, zh-CN locale, new UI, classic terminal
engine, the Nix Zsh terminal, and the initial `apac` Java region preference.
It appends the snippets in `home/files/jetbrains/vmoptions/` and the bundled
input helper agent to discovered vmoptions files.

The override permits Wayland, project writes and host Trash access. X11,
fallback X11, SSH-agent and GPG-agent sockets are disabled. Input-method
variables are adjusted for JetBrains' Wayland runtime. Base vmoptions and
project/history state remain owned by the IDE.

JetBrains' actual private roots are `~/.var/app/APP_ID/config`, `data` and
`cache`. The `home/` links are an inspection view of those roots, not another
copy of the settings. Java Preferences live in the app-private `.java`.

## Zed

`zed` and `zeditor` launch the official archive repackaged by
`pkgs/zed-editor.nix`, wrapped with nixGL. Preferences, SSH targets and other
editor state stay in `~/.config/zed/` and `~/.local/share/zed/`.
Update Asset `zed-editor`, then switch Home Manager; the in-app updater is
disabled because Nix owns the application files.

Keep native Wayland enabled for Fcitx input. `WAYLAND_DISPLAY= zeditor` is a
diagnostic fallback for Wayland startup/keymap failures; forcing XWayland can
change Chinese input behavior.
