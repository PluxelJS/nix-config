{
  config,
  lib,
  pkgs,
  ...
}:
let
  appImageAssociations = lib.genAttrs [
    "application/vnd.appimage"
    "application/x-iso9660-appimage"
    "application/x-appimage"
  ] (_: [ "it.mijorus.gearlever.desktop" ]);
in
lib.mkIf config.ahdg.features.gui {
  home.packages = [
    # These applications use GPU-backed native rendering. On CachyOS they need
    # the same host GL bridge as Ghostty and LocalSend.
    (config.lib.nixGL.wrap pkgs.chatgpt)
    (config.lib.nixGL.wrap pkgs.meatshell)
    (config.lib.nixGL.wrap pkgs.gearlever)
  ];

  xdg.mimeApps = lib.mkIf config.ahdg.features.desktopXdg {
    associations.added = appImageAssociations;
    defaultApplications = appImageAssociations;
  };

  programs.zed-editor = {
    enable = true;
    package = config.lib.nixGL.wrap pkgs.zed-editor-bin;
  };

  # Use the same service name and host CLI as the packaged Quickshell UI.
  # A second, Nix-specific unit can otherwise race a manually recovered DMS.
  systemd.user.services.dms = {
    Unit = {
      Description = "Dank Material Shell";
      After = [ "graphical-session.target" ];
      Requisite = [ "graphical-session.target" ];
      PartOf = [ "mango-session.target" ];
      ConditionEnvironment = [
        "WAYLAND_DISPLAY"
        "XDG_CURRENT_DESKTOP=mangowc"
      ];
      StartLimitIntervalSec = 0;
      # Updating unrelated packages must never tear down the live shell.
      X-SwitchMethod = "keep-old";
    };
    Service = {
      Type = "dbus";
      BusName = "org.freedesktop.Notifications";
      ExecStart = "/usr/bin/dms run --session";
      ExecReload = "/usr/bin/kill -USR1 $MAINPID";
      Restart = "always";
      RestartSec = 5;
      TimeoutStartSec = 90;
      TimeoutStopSec = 10;
      Environment = [
        "DMS_DISABLE_POLKIT=1"
        # systemd splits unquoted assignments on spaces, dropping the flags.
        ''"DMS_DEFAULT_LAUNCH_PREFIX=${pkgs.systemd}/bin/systemd-run --user --scope --collect --quiet --"''
        "PATH=${config.home.homeDirectory}/.local/bin:${config.home.homeDirectory}/.nix-profile/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin"
      ];
    };
    Install.WantedBy = [ "mango-session.target" ];
  };

  home.activation.ensureDmsService = lib.hm.dag.entryAfter [ "reloadSystemd" ] ''
    if ${pkgs.systemd}/bin/systemctl --user --quiet is-active mango-session.target; then
      ${pkgs.systemd}/bin/systemctl --user start dms.service
    fi
  '';
}
