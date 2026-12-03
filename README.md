# CachyOS Home Manager setup

User environment for an x86_64 CachyOS/Arch workstation. Nix manages shell
tools, desktop applications, configuration and user services. The host supplies
drivers, the compositor, login services and system packages. Development tools
use a shared writable mise installation.

## Install

Start from CachyOS KDE with a normal desktop user. Run as that user:

```bash
curl -fsSL https://raw.githubusercontent.com/PluxelJS/nix-config/main/bootstrap/install.sh | bash
```

The installer installs Git if needed, clones into `~/.config/nix`, then runs
`setup`. An existing clean checkout is fast-forwarded; a checkout with local
edits is used without pulling. Setup installs host dependencies and switches Home Manager. Sudo
authentication is required for host changes.

From an existing checkout:

```bash
./setup --check              # preview
./setup                      # install or reconcile the desktop
./setup --flatpaks            # install deferred desktop Flatpaks and Code Studio
./setup --verify              # validate the active profile
```

Log out and back in after group membership changes. Reboot after installing
kernel modules. Set your machine-local Git identity before creating commits:

```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

See [bootstrap options](docs/cachyos-bootstrap.md) and the
[software inventory](docs/software.md) for what gets installed.

## Maintain

Run `ahdg` for the interactive maintenance shell, or use it directly from your terminal.

```bash
ahdg disk --quick            # check free space
ahdg disk ~/code             # largest entries in a directory
ahdg large ~/code            # largest files by space allocated on disk
ahdg clean                   # preview common desktop and development caches
ahdg verify                  # verify the active desktop deployment
ahdg nixup --check           # preview published config changes
ahdg nixup                   # fetch published config and apply committed locks
```

`ahdg nixup` forwards all arguments to the standalone `nixup`. Use `--home` for a
Home Manager update, `--latest` to refresh inputs and assets, or `--local` to
apply workspace edits. See the [maintenance shell](docs/operations.md#maintenance-shell)
and [update modes](docs/operations.md#updates) for details.

## Profiles and local settings

| Profile | Flake output | Defaults |
| --- | --- | --- |
| Desktop | `current` | Shell, GUI, fonts, portals, Flatpak integration, development services |
| Shell | `current-shell` | Shell and fonts |
| Container | `current-container` | Shell |

```bash
./setup --profile shell
home-manager switch --flake ~/.config/nix#current-shell --impure
```

Portable outputs read `USER` and `HOME`, so direct Nix commands need `--impure`.
The optional `~/.config/ahdg/home.nix` is loaded for the current account:

```nix
{ ... }:
{
  ahdg.extraFeatures = [ ];
  ahdg.disabledFeatures = [ "fastfetch" ];
}
```

Defaults live in [profiles.json](profiles.json); feature options and their
dependencies are declared in [profile.nix](home/modules/profile.nix). Resolved
settings are written under `~/.config/ahdg/` for the maintenance tools. Git
identity, credentials, databases and application history stay in the user's home.

## Find the right file

| Task | Source |
| --- | --- |
| Change Nix inputs or exported outputs | [flake.nix](flake.nix) |
| Change package/resource pins | [sources.json](sources.json), [update-sources.py](tools/update-sources.py) |
| Change profiles or default features | [profiles.json](profiles.json) |
| Change host/AUR/Flatpak application selection | [cachyos.toml](bootstrap/cachyos.toml) |
| Change shell behavior | [shell modules](home/modules/shell/), [zsh snippets](home/files/zsh/) |
| Change desktop integration | [GUI modules](home/modules/gui/) |
| Change native application config or first-run seeds | [home/files](home/files/) |
| Change bootstrap logic | [Go source](tools/cachyos-bootstrap/), [bootstrap notes](bootstrap/README.md) |

## Guides

- [Software](docs/software.md): purpose, installation source, configuration and updates.
- [Operations](docs/operations.md): updates, switches, verification, recovery and backups.
- [Bootstrap](docs/cachyos-bootstrap.md): fresh install and host repair.
- [Ownership](docs/system-boundary.md): enforced config, first-run defaults and local state.
- [Reproducibility](docs/reproducibility.md): locks, downloads and rollback limits.
- [Themes](docs/theme-stack.md): fonts, light/dark mode and DMS colors.
- [IDE integration](docs/ide-integration.md): Code Studio, JetBrains and shared tools.
- [Git authentication](docs/gh-auth.md): OAuth, wallet and GitHub CLI.
- [Shell shortcuts](docs/shell-shortcuts.md), [shortcut policy](docs/shortcut-policy.md).
- [Optional n2n console](docs/n2n.md): EasyN2N-compatible LAN connection setup.
