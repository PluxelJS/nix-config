#!/bin/sh
set -eu

# Run inside Mango, never from Home Manager's possibly stale terminal session.
: "${XDG_RUNTIME_DIR:?}" "${WAYLAND_DISPLAY:?}"
test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"

# The upgrade bridge expires with the former compositor. Remove its dangling
# entrypoint now that this session has successfully loaded the TOML config.
mango_legacy_entrypoint="${XDG_CONFIG_HOME:-$HOME/.config}/mango/config.conf"
if [ -L "$mango_legacy_entrypoint" ] && [ ! -e "$mango_legacy_entrypoint" ]; then
  case "$(readlink "$mango_legacy_entrypoint")" in
    /proc/[0-9]*/root/run/user/*/mango-upgrade-*.conf)
      rm -f -- "$mango_legacy_entrypoint"
      ;;
  esac
fi

unset GTK_IM_MODULE
# DBus brokers can forward activation-environment updates to systemd even
# without --systemd. Clear DBus first, then remove the forwarded empty value.
GTK_IM_MODULE='' dbus-update-activation-environment GTK_IM_MODULE
systemctl --user unset-environment GTK_IM_MODULE
dbus-update-activation-environment --systemd \
  PATH XDG_DATA_DIRS XDG_CONFIG_DIRS DISPLAY XAUTHORITY MANGO_INSTANCE_SIGNATURE \
  XDG_MENU_PREFIX WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE \
  XDG_SESSION_DESKTOP DESKTOP_SESSION DMS_DISABLE_POLKIT \
  ELECTRON_OZONE_PLATFORM_HINT GDK_BACKEND GTK_THEME GTK_USE_PORTAL INPUT_METHOD \
  MOZ_ENABLE_WAYLAND NIXOS_OZONE_WL OZONE_PLATFORM QT_IM_MODULE QT_IM_MODULES \
  QT_QPA_PLATFORM SDL_IM_MODULE GLFW_IM_MODULE XMODIFIERS XCURSOR_THEME XCURSOR_SIZE

# On a fresh login systemd may not have loaded this unit yet. reset-failed
# then returns nonzero even though start can load it normally. This cleanup
# must not abort the entire session (including the Polkit agent and CopyQ).
systemctl --user reset-failed dms.service || true
systemctl --user start mango-session.target
# Also recover a stopped shell if the target was already active.
systemctl --user start dms.service
systemctl --user restart xdg-desktop-portal.service
