# Code Studio Flatpak

Local package for `io.github.trumank.CodeStudio`, selected by the desktop
Flatpak list. It repackages upstream VS Code, builds Zsh and uses the
Freedesktop SDK runtime. Archive URLs/hashes and the SDK branch are recorded
in [`io.github.trumank.CodeStudio.yml`](io.github.trumank.CodeStudio.yml).

## Install or rebuild

The first `setup --flatpaks` installs the package if it is missing. Rebuild
after changing the manifest, launcher or bundled configuration:

```bash
bash bootstrap/codestudio/install-code-studio.sh "$PWD"
```

Run from the repository root with `flatpak`, `flatpak-builder` and
`desktop-file-utils` installed. The installer obtains the manifest's SDK
branch from the manifest and reuses an installed user or system SDK. Missing
dependencies come from Flathub. It downloads the locked archives, then installs
or updates the local app. It preserves the app's private data when changing package
origin. Close/reopen editor windows to use the new package.

| Artifact | Location |
| --- | --- |
| Build/cache | `$XDG_CACHE_HOME/ahdg-code-studio-flatpak-{build,state}`; default `~/.cache` |
| Local repository | `$XDG_DATA_HOME/ahdg/flatpak-repos/code-studio`; default `~/.local/share` |
| User remote | `ahdg-code-studio`, local unsigned single-app repository, not enumerated in searches |
| Editor home | `~/.var/app/io.github.trumank.CodeStudio/home` |
| Editor user data | Private home `.local/share/code-studio/code-user-data` |
| Extensions | Private home `.vscode/extensions` |

## Package changes

Refresh VS Code/Zsh archive URLs and SHA-256 values together. Keep the SDK
branch current and verify the resulting editor on the target desktop:
font clarity, Fcitx input, terminal startup, shared tool lookup and Dev
Containers. Build success alone does not check those interactive behaviors.

The package is Wayland-only and sets Electron's Wayland hint locally. Editor
preferences are seeded only when missing. Home Manager supplies shared tools,
Git/wallet access, desktop resources and the Podman/GIO/Wine bridges; see
[IDE integration](../../docs/ide-integration.md).

The launcher normalizes private-home `~/code` arguments to the host project
path. It preserves mise's host paths while changing `HOME`/XDG for private
editor state. Existing custom `.zshenv` files remain user-owned; managed shell
startup files keep login-shell probes usable.

## Diagnostics

```bash
# Launcher paths and command lookup
flatpak run --command=code-studio \
  io.github.trumank.CodeStudio --print-code-studio-env

# Shell using the app's private home
flatpak run --command=code-studio-shell io.github.trumank.CodeStudio

# Effective Git sources without credential values
flatpak run --command=code-studio-shell \
  io.github.trumank.CodeStudio -lc \
  'git config --global --includes --show-origin --name-only --list'

# Rootless Podman connection used by the docker bridge
flatpak run --command=code-studio-shell \
  io.github.trumank.CodeStudio -lc 'docker version'
```

For `node: not found` in an extension while the terminal works, inspect that
extension's logs and its login-shell probe. Restart after a launcher or mount
change. Environment ownership is documented in [ENVIRONMENT.md](ENVIRONMENT.md).
