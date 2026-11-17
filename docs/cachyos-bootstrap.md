# CachyOS bootstrap

The supported starting point is an x86_64 CachyOS KDE installation with a
normal desktop user and working sudo. Bootstrap prepares host packages and
Nix, then applies Home Manager. Application selection is listed in
[software](software.md).

## First installation

Run as the desktop user:

```bash
curl -fsSL https://raw.githubusercontent.com/PluxelJS/nix-config/main/bootstrap/install.sh | bash
```

The installer adds Git if missing and clones to `~/.config/nix`. Re-running
it fast-forwards a clean checkout or uses local edits without pulling.
For a manual clone:

```bash
sudo pacman -S --needed git
git clone https://github.com/PluxelJS/nix-config.git ~/.config/nix
~/.config/nix/setup --check
~/.config/nix/setup
```

The normal apply sequence:

1. Install Nix and paru from host repositories when missing.
2. Repair Nix build users, runtime directories and store permissions; start
   the daemon and verify access before using the locked Home Manager CLI.
3. Install missing repository packages, explicit AUR exceptions and desktop
   extras for the selected profile; add required hardware groups.
4. Apply LocalSend firewall policy and Atop recording policy where enabled.
5. Switch Home Manager, which provisions missing mise tools and user config.

Pacman/paru installs run non-interactively after sudo authentication. AUR
packages come only from the declared package/command allowlists. Bootstrap
installs missing dependencies; full host upgrades remain a separate
[maintenance operation](operations.md#updates).

Flatpaks are deferred from the default flow:

```bash
~/.config/nix/setup --flatpaks
```

This installs missing declared Flathub apps and the local Code Studio package.
It does not update every installed app or rebuild an already installed Code
Studio. Use `flatpak --user update` and the
[Code Studio rebuild command](../bootstrap/codestudio/README.md#install-or-rebuild)
for those operations.

Log out and back in after `nix-users` or `openrazer` group changes. Reboot
after DKMS/kernel-module installation. Then validate:

```bash
~/.config/nix/setup --verify
```

Git identity is local: configure `git config --global user.name` and
`git config --global user.email` before creating commits.

## Profiles and options

`profiles.json` defines the shared profile names, flake outputs and feature
presets. `home/modules/profile.nix` defines feature dependencies. The local
`~/.config/ahdg/home.nix` can override features; activation writes resolved
metadata under `~/.config/ahdg/`.

```bash
./setup --profile shell
./setup --profile container
./setup --minimal
./setup --with-flatpaks
./setup --no-switch
```

| Option | Effect |
| --- | --- |
| `--profile shell` | Shell tools and fonts |
| `--profile container` | Shell tools without fonts or desktop |
| `--minimal` | Skip host desktop extras and optional Flatpaks; retain the selected Home Manager profile |
| `--with-flatpaks` | Include remote and local Flatpak installs in this bootstrap run |
| `--no-switch` | Prepare the host without activating Home Manager |
| `--no-install-nix`, `--no-install-paru` | Skip the respective installation step |
| `--flake NAME` | Select a specific exported Home Manager output |

Use `./setup --check` for a preview. Lower-level bootstrap commands preview
by default and apply with `--apply`:

```bash
bootstrap/cachyos.sh deps --profile desktop
bootstrap/cachyos.sh deps --profile desktop --apply
bootstrap/cachyos.sh firewall --apply
bootstrap/cachyos.sh atop --apply
bootstrap/cachyos.sh flatpaks --apply
bootstrap/cachyos.sh pull-gui-config
bootstrap/cachyos.sh cleanup
bootstrap/cachyos.sh verify --verbose
```

`firewall` repairs the LocalSend UFW profile and TCP/UDP 53317 rules. `atop`
repairs the 10-second recorder and seven-day retention. GUI import, cleanup,
service diagnostics and backup procedures are in [operations](operations.md).

## Change or rebuild bootstrap

Profiles live in `profiles.json`; host packages, AUR exceptions, browser and
Flatpak lists live in `bootstrap/cachyos.toml`. System policy files are under
`bootstrap/ufw/` and `bootstrap/atop/`. Home Manager owns the user environment.

The thin shell entrypoint runs the committed Go binary. See
[bootstrap/README.md](../bootstrap/README.md) for source and build commands.
