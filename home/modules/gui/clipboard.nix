{
  config,
  lib,
  pkgs,
  ...
}:
let
  copyqPolicy = {
    autostart = "false";
    check_clipboard = "true";
    check_selection = "false";
    clipboard_notification_lines = "0";
    expire_tab = "0";
    maxitems = "20000";
    save_on_app_deactivated = "true";
  };
  policyFile = pkgs.writeText "copyq-policy.json" (builtins.toJSON copyqPolicy);
  policyTool = "${pkgs.python3}/bin/python3 ${../../files/gui/copyq-policy.py}";
  runtimeCommands = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      name: value:
      "timeout 2s ${lib.getExe pkgs.copyq} config ${lib.escapeShellArg name} ${lib.escapeShellArg value} >/dev/null 2>&1 || true"
    ) copyqPolicy
  );
  disableDmsClipboard = pkgs.writeShellScript "ahdg-disable-dms-clipboard" ''
    # The backend socket can appear shortly after the shell starts.
    for _ in $(${pkgs.coreutils}/bin/seq 1 50); do
      if /usr/bin/dms clipboard config set --disable >/dev/null 2>&1; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 0.2
    done
  '';
in
lib.mkIf config.ahdg.features.gui {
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
      "QT_PLUGIN_PATH=${config.ahdg.kde.runtime.qtPluginPath}"
    ];
    Restart = lib.mkForce "always";
    RestartSec = 2;
    # The wrapper returns 143 after the expected SIGTERM on a managed restart.
    SuccessExitStatus = 143;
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

  home.activation.disableDmsClipboard = lib.hm.dag.entryAfter [ "ensureDmsService" ] ''
    if ${pkgs.systemd}/bin/systemctl --user --quiet is-active mango-session.target; then
      ${pkgs.systemd}/bin/systemctl --user restart ahdg-disable-dms-clipboard.service 2>/dev/null || true
    fi
  '';

  home.activation.hideDmsClipboardWidget = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    dms_settings="${config.xdg.configHome}/DankMaterialShell/settings.json"
    if [[ -f "$dms_settings" ]]; then
      tmp="$(mktemp "$(dirname "$dms_settings")/.settings.XXXXXX")"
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

  home.activation.configureCopyqPolicy =
    lib.hm.dag.entryBetween [ "reloadSystemd" ] [ "linkGeneration" ]
      ''
        copyq_config="${config.xdg.configHome}/copyq/copyq.conf"
        # A running server receives policy through IPC. Stop it only when the
        # legacy Fusion style needs removal, preserving the monitor on switches.
        if ! ${pkgs.systemd}/bin/systemctl --user --quiet is-active copyq.service || \
          ${policyTool} needs-migration "$copyq_config"; then
          if ${pkgs.systemd}/bin/systemctl --user --quiet is-active copyq.service; then
            ${pkgs.systemd}/bin/systemctl --user stop copyq.service
          fi
          ${policyTool} apply "$copyq_config" ${policyFile}
        fi
      '';

  home.activation.applyCopyqRuntimePolicy = lib.hm.dag.entryAfter [ "ensureCopyqService" ] ''
    if ${pkgs.systemd}/bin/systemctl --user --quiet is-active copyq.service; then
      ${runtimeCommands}
    fi
  '';
}
