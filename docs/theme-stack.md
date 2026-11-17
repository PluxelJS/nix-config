# Themes, fonts and runtime colors

| Surface | Selection | Owner |
| --- | --- | --- |
| Light palette | Catppuccin Latte, Lavender accent | Nix assets; `ahdg-theme` applies it |
| Dark palette | Catppuccin Macchiato, Lavender accent; default mode | Nix assets; `ahdg-theme` applies it |
| Qt widget style | Darkly, matching Nix KDE plugins | Nix |
| Icons | Papirus with Breeze resources | Nix |
| Cursor | Bibata Modern Ice, size 24 | Nix |
| UI fonts | Inter with Source Han CJK fallbacks | Nix fontconfig |
| Monospace | Maple Mono NF CN | Nix fontconfig/editor defaults |
| Ghostty color overlay | `~/.config/ghostty/config-dankcolors` | DMS, writable |
| Mango colors, cursor, layout and monitors | `home/files/mango/` | Nix |

Theme options live in `home/modules/gui/theme-policy.nix`. The runtime module
resolves both light/dark assets; GTK, Plasma and Flatpak consume the same
names. Fontconfig policy lives in `fontconfig.nix`. Add non-nixpkgs fonts to
`home/assets/fonts/custom/`; they are copied to `~/.local/share/fonts/custom/`.

## Change mode

```bash
ahdg-theme apply light
ahdg-theme apply dark
```

These explicit commands update toolkit/session values and KDE preferences.
Home Manager activation invokes the apply command with `--preserve-kde`, so
existing writable KDE GUI choices survive switches. Missing KDE files are
seeded from `home/files/kde/` and `home/files/dolphin/`.

The generated session environment is
`~/.config/ahdg/theme/session.env`. Dolphin and portal services read it;
the apply command refreshes the relevant services. Apps that follow GTK/KDE
or the XDG Settings portal inherit the mode without per-app theme hooks.

To enable automatic scheduling in `~/.config/ahdg/home.nix`:

```nix
{ ... }:
{
  ahdg.theme.autoSwitch.enable = true;
  services.darkman.settings = {
    lat = 25.0;
    lng = 121.5;
  };
}
```

Set latitude/longitude for the intended location; without overrides, the
repository defaults are `22.3`, `114.2`. Darkman supplies the optional
scheduler and Settings portal backend. With
auto-switching disabled, Settings uses GTK/KDE. Keep session variables in
the host session and theme environment file so DBus-activated applications
receive the same values.

## Mutable files and Flatpak copies

DMS writes only the Ghostty overlay used by this configuration. Mango loads
its Nix-managed `colors.conf`, `cursor.conf`, `layout.conf` and `monitors.conf`;
it does not source DMS-generated Mango fragments. Preserve monitor rules in
the repository to keep scale, mode and placement consistent.

Fontconfig, GTK and scanned theme/icon/cursor/Fcitx resources are materialized
as regular files or directories for Flatpak visibility. Nix still owns those
assets and refreshes them on switch. KDE preference files and DMS colors
remain writable state. See [ownership](system-boundary.md).

New application theme ports should accompany a managed application runtime.
Prefer first-run defaults and toolkit/portal settings over continually
rewriting GUI preferences. Fcitx is the existing split case: its runtime is
host-owned while Nix manages input policy, theme and Rime resources.
