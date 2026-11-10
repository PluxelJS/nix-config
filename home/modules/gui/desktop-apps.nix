{
  config,
  lib,
  pkgs,
  ...
}:
let
  copyqKdeRuntime = pkgs.symlinkJoin {
    name = "copyq-kde-theme-runtime";
    paths = [
      pkgs.darkly
      pkgs.kdePackages.breeze
      pkgs.kdePackages.plasma-integration
    ];
  };
  copyqPolicy = {
    autostart = "false";
    check_clipboard = "true";
    check_selection = "false";
    clipboard_notification_lines = "0";
    expire_tab = "0";
    maxitems = "20000";
    save_on_app_deactivated = "true";
  };
  copyqPolicyCommands = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      name: value: "upsert_copyq_option ${lib.escapeShellArg name} ${lib.escapeShellArg value}"
    ) copyqPolicy
  );
  copyqRuntimeCommands = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      name: value: "      timeout 2s ${lib.getExe pkgs.copyq} config ${lib.escapeShellArg name} ${lib.escapeShellArg value} >/dev/null 2>&1 || true"
    ) copyqPolicy
  );

  disableDmsClipboard = pkgs.writeShellScript "ahdg-disable-dms-clipboard" ''
    # The backend socket can appear shortly after the shell starts. Repeat the
    # command because DMS persists clipboard tracking state in its own database.
    for _ in $(${pkgs.coreutils}/bin/seq 1 50); do
      if /usr/bin/dms clipboard config set --disable >/dev/null 2>&1; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 0.2
    done
  '';

in
lib.mkIf config.ahdg.features.gui {
  # Plasma consumes XDG autostart entries itself. Minimal compositors such as
  # Mango use dex as the session-side reader, so ordinary GUI applications keep
  # sharing the same declarative files. CopyQ and DMS are session services
  # instead: they must survive Home Manager switches and be restartable.
  home.packages = [
    # Both applications use GPU-backed native rendering. On CachyOS they need
    # the same host GL bridge as Ghostty and LocalSend.
    (config.lib.nixGL.wrap pkgs.chatgpt)
    (config.lib.nixGL.wrap pkgs.meatshell)
  ];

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

  systemd.user.services.ahdg-disable-dms-clipboard = {
    Unit = {
      Description = "Disable DMS clipboard tracking";
      Requires = [ "dms.service" ];
      After = [ "dms.service" ];
      PartOf = [ "mango-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = disableDmsClipboard;
      RemainAfterExit = true;
    };
    Install.WantedBy = [ "mango-session.target" ];
  };

  services.copyq = {
    enable = true;
    package = pkgs.copyq;
    systemdTarget = "mango-session.target";
    forceXWayland = false;
  };

  systemd.user.services.copyq.Service = {
    Environment = [
      "QT_QPA_PLATFORM=wayland"
      "QT_QPA_PLATFORMTHEME=kde"
      "QT_QPA_PLATFORMTHEME_QT6=kde"
      "QT_PLUGIN_PATH=${copyqKdeRuntime}/lib/qt-6/plugins"
    ];
    Restart = lib.mkForce "always";
    RestartSec = 2;
    # CopyQ's wrapper converts the expected SIGTERM during a managed restart
    # into exit code 143. Do not leave the user manager degraded after switch.
    SuccessExitStatus = 143;
  };

  home.activation.ensureDmsService = lib.hm.dag.entryAfter [ "reloadSystemd" ] ''
    if ${pkgs.systemd}/bin/systemctl --user --quiet is-active mango-session.target; then
      ${pkgs.systemd}/bin/systemctl --user start dms.service
    fi
  '';

  home.activation.disableDmsClipboard = lib.hm.dag.entryAfter [ "ensureDmsService" ] ''
    if ${pkgs.systemd}/bin/systemctl --user --quiet is-active mango-session.target; then
      ${pkgs.systemd}/bin/systemctl --user restart ahdg-disable-dms-clipboard.service 2>/dev/null || true
    fi
  '';

  home.activation.hideDmsClipboardWidget = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    dms_settings="${config.xdg.configHome}/DankMaterialShell/settings.json"
    if [[ -f "$dms_settings" ]]; then
      tmp="$(mktemp)"
      if ${pkgs.jq}/bin/jq '.showClipboard = false' "$dms_settings" > "$tmp"; then
        chmod --reference="$dms_settings" "$tmp"
        mv "$tmp" "$dms_settings"
      else
        rm -f "$tmp"
      fi
    fi
  '';

  home.activation.ensureCopyqService = lib.hm.dag.entryAfter [ "reloadSystemd" ] ''
    if ${pkgs.systemd}/bin/systemctl --user --quiet is-active mango-session.target; then
      ${pkgs.systemd}/bin/systemctl --user start copyq.service 2>/dev/null || true
    fi
  '';

  home.activation.configureCopyqPolicy = lib.hm.dag.entryBetween [ "reloadSystemd" ] [ "linkGeneration" ] ''
    copyq_config="${config.xdg.configHome}/copyq/copyq.conf"
    # A running server receives policy through IPC below. Only the legacy
    # style migration needs an offline edit; ordinary switches must preserve
    # the clipboard monitor and its Wayland window.
    if ! ${pkgs.systemd}/bin/systemctl --user --quiet is-active copyq.service || ${pkgs.gawk}/bin/awk '
      /^\[Options\]$/ { in_options = 1; next }
      /^\[/ { in_options = 0 }
      in_options && /^style=/ { found = 1 }
      END { exit !found }
    ' "$copyq_config"; then
      if ${pkgs.systemd}/bin/systemctl --user --quiet is-active copyq.service; then
        ${pkgs.systemd}/bin/systemctl --user stop copyq.service
      fi

      install -dm755 "$(dirname "$copyq_config")"
      if [[ ! -e "$copyq_config" ]]; then
        printf '[Options]\n' > "$copyq_config"
      fi

      upsert_copyq_option() {
        local key=$1
        local value=$2
        local tmp

        tmp="$(mktemp)"
        ${pkgs.gawk}/bin/awk -v key="$key" -v value="$value" '
          /^\[Options\]$/ {
            seen_options = 1
            in_options = 1
            print
            next
          }

          /^\[/ {
            if (in_options && !done) {
              print key "=" value
              done = 1
            }
            in_options = 0
          }

          in_options && index($0, key "=") == 1 {
            if (!done) {
              print key "=" value
              done = 1
            }
            next
          }

          { print }

          END {
            if (!seen_options) {
              print "[Options]"
            }
            if (!done) {
              print key "=" value
            }
          }
        ' "$copyq_config" > "$tmp"
        mv "$tmp" "$copyq_config"
      }

      remove_copyq_option() {
        local key=$1
        local tmp

        tmp="$(mktemp)"
        ${pkgs.gawk}/bin/awk -v key="$key" '
          /^\[Options\]$/ { in_options = 1; print; next }
          /^\[/ { in_options = 0 }
          in_options && index($0, key "=") == 1 { next }
          { print }
        ' "$copyq_config" > "$tmp"
        mv "$tmp" "$copyq_config"
      }

      # CopyQ previously forced Fusion, which bypassed kdeglobals and made the
      # window light. With no app-specific style it follows KDE/Darkly normally.
      remove_copyq_option style

      ${copyqPolicyCommands}
    fi
  '';

  home.activation.applyCopyqRuntimePolicy = lib.hm.dag.entryAfter [ "ensureCopyqService" ] ''
    if ${pkgs.systemd}/bin/systemctl --user --quiet is-active copyq.service; then
${copyqRuntimeCommands}
    fi
  '';
}
