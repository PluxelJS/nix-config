{
  config,
  lib,
  pkgs,
  ...
}:
let
  autoSwitchEnabled = config.ahdg.theme.autoSwitch.enable;
  themeEnvironmentFile = "${config.xdg.configHome}/ahdg/theme/session.env";
  kde = config.ahdg.kde.runtime;
  mkDbusService =
    {
      description,
      busName,
      command,
      graphical ? true,
      unit ? { },
      service ? { },
      install ? { },
    }:
    {
      Unit = {
        Description = description;
      }
      // lib.optionalAttrs graphical {
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      }
      // unit;
      Service = {
        Type = "dbus";
        BusName = busName;
        ExecStart = command;
        Restart = "on-failure";
      }
      // service;
    }
    // lib.optionalAttrs (install != { }) { Install = install; };
in
lib.mkIf config.ahdg.features.portal {
  xdg.configFile."xdg-desktop-portal/portals.conf".force = true;

  home.activation.syncGraphicalSessionEnvironment = lib.hm.dag.entryBefore [ "reloadSystemd" ] ''
    if command -v dbus-update-activation-environment >/dev/null 2>&1; then
      if [[ -n "''${WAYLAND_DISPLAY:-}" && -S "''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/$WAYLAND_DISPLAY" ]]; then
        # Never import a stale host/session menu prefix (historically `arch-`)
        # over the Nix KDE runtime selected by this generation.
        export XDG_MENU_PREFIX=plasma-
        export XDG_CONFIG_DIRS=${lib.escapeShellArg "${kde.plasmaWorkspace}/etc/xdg:/etc/xdg"}
        dbus-update-activation-environment --systemd \
          WAYLAND_DISPLAY \
          DISPLAY \
          XDG_RUNTIME_DIR \
          XDG_SESSION_TYPE \
          XDG_CURRENT_DESKTOP \
          DESKTOP_SESSION \
          XDG_MENU_PREFIX \
          XDG_CONFIG_DIRS \
          QT_QPA_PLATFORM \
          QT_QPA_PLATFORMTHEME \
          KDE_SESSION_VERSION \
          KDE_FULL_SESSION \
          NIX_XDG_DESKTOP_PORTAL_DIR
      fi
    fi
  '';

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;

    extraPortals = lib.optional autoSwitchEnabled pkgs.darkman ++ [
      pkgs.kdePackages.kwallet
      pkgs.kdePackages.xdg-desktop-portal-kde
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-wlr
    ];

    config.common = {
      default = [
        "kde"
        "gtk"
        "*"
      ];

      # GTK's folder chooser keeps Ctrl+L path entry usable; KDE's portal
      # directory picker currently hides that basic workflow.
      "org.freedesktop.impl.portal.FileChooser" = [
        "gtk"
        "kde"
        "*"
      ];

      "org.freedesktop.impl.portal.ScreenCast" = [
        "wlr"
        "*"
      ];

      "org.freedesktop.impl.portal.RemoteDesktop" = [
        "wlr"
        "*"
      ];

      "org.freedesktop.impl.portal.Screenshot" = [
        "wlr"
        "gtk"
        "*"
      ];

      "org.freedesktop.impl.portal.Settings" = lib.optionals autoSwitchEnabled [ "darkman" ] ++ [
        "gtk"
        "kde"
        "*"
      ];

      "org.freedesktop.impl.portal.Secret" = [
        "kwallet"
        "*"
      ];
    };
  };

  systemd.user.services = {
    kwalletd6 = mkDbusService {
      description = "KDE Wallet Daemon";
      busName = "org.kde.kwalletd6";
      command = lib.getExe' kde.kwallet "kwalletd6";
      service.Slice = "session.slice";
      install.WantedBy = [ "graphical-session.target" ];
    };

    xdg-desktop-portal = mkDbusService {
      description = "Portal service (Nix runtime)";
      busName = "org.freedesktop.portal.Desktop";
      command = "${kde.portal}/libexec/xdg-desktop-portal";
      service = {
        Slice = "session.slice";
        RestartSec = 1;
      };
    };

    xdg-document-portal = mkDbusService {
      description = "Document portal service (Nix runtime)";
      busName = "org.freedesktop.portal.Documents";
      command = "${kde.portal}/libexec/xdg-document-portal";
      graphical = false;
      service.Slice = "session.slice";
    };

    xdg-permission-store = mkDbusService {
      description = "Portal permission store (Nix runtime)";
      busName = "org.freedesktop.impl.portal.PermissionStore";
      command = "${kde.portal}/libexec/xdg-permission-store";
      graphical = false;
      service.Slice = "session.slice";
    };

    plasma-xdg-desktop-portal-kde = mkDbusService {
      description = "Xdg Desktop Portal For KDE";
      busName = "org.freedesktop.impl.portal.desktop.kde";
      command = lib.getExe kde.portalKdeLauncher;
      service = {
        Slice = "session.slice";
        EnvironmentFile = themeEnvironmentFile;
        Environment = [
          "XDG_MENU_PREFIX=plasma-"
          "XDG_CONFIG_DIRS=${kde.plasmaWorkspace}/etc/xdg:/etc/xdg"
        ];
        RestartSec = 1;
      };
    };

    xdg-desktop-portal-gtk = mkDbusService {
      description = "GTK portal backend (Nix runtime)";
      busName = "org.freedesktop.impl.portal.desktop.gtk";
      command = "${kde.portalGtk}/libexec/xdg-desktop-portal-gtk";
      service = {
        EnvironmentFile = themeEnvironmentFile;
        RestartSec = 1;
      };
    };

    xdg-desktop-portal-wlr = mkDbusService {
      description = "Portal service (wlroots implementation)";
      busName = "org.freedesktop.impl.portal.desktop.wlr";
      command = "${kde.portalWlr}/libexec/xdg-desktop-portal-wlr";
      unit.ConditionEnvironment = [ "WAYLAND_DISPLAY" ];
      service.EnvironmentFile = themeEnvironmentFile;
    };
  };

}
