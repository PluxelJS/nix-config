{
  config,
  lib,
  pkgs,
  ...
}:
let
  runtime = config.ahdg.theme.runtime;
  mangoTarget = "${config.xdg.configHome}/mango";
  mangoSource = ../../files/mango;
  copyqToggle = pkgs.writeShellScript "copyq-toggle" ''
    set -euo pipefail
    # CopyQ can report visible=true without a mapped Wayland surface.
    # Ask the compositor before deciding which half of the toggle to run.
    visible=$(mmsg get all-clients | ${lib.getExe pkgs.jq} -r '
      any(.clients[];
        ((.appid | ascii_downcase) == "com.github.hluk.copyq" or
         (.appid | ascii_downcase) == "copyq") and .is_visible)
    ')
    if [[ "$visible" == true ]]; then
      ${lib.getExe pkgs.copyq} hide
    else
      ${lib.getExe pkgs.copyq} hide
      ${lib.getExe pkgs.copyq} show
    fi
  '';
  staticFiles = [
    "colors.toml"
    "cursor.toml"
    "appearance.toml"
    "config.toml"
    "bindings.toml"
    "dms.toml"
    "env.toml"
    "layout.toml"
    "monitors.toml"
    "rules.toml"
    "rules/10-float-and-geometry.toml"
    "rules/20-tags.toml"
    "rules/90-games.toml"
    "startup.toml"
  ];
  scriptFiles = [
    "scripts/browser-activate.sh"
    "scripts/dump-active-window.sh"
    "scripts/force-kill-focused.sh"
    "scripts/lid-internal-output.sh"
    "scripts/overview-spotlight-toggle.sh"
    "scripts/screenshot.sh"
    "scripts/session-start.sh"
    "scripts/spawn"
  ];
in
lib.mkIf config.ahdg.features.gui {
  home.activation.prepareMangoConfig = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    if [[ -L "${mangoTarget}" || -f "${mangoTarget}" ]]; then
      rm -f "${mangoTarget}"
    fi

    mango_session_target="${config.xdg.configHome}/systemd/user/mango-session.target"
    if [[ -e "$mango_session_target" && ! -L "$mango_session_target" ]]; then
      rm -f "$mango_session_target"
    fi
  '';

  home.activation.installMangoConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    install -dm755 "${mangoTarget}"
    rm -f "${mangoTarget}/scripts/clipboard-image-dump.sh"
    rm -f "${mangoTarget}/dms/outputs.conf"
    rm -rf "${mangoTarget}/dms/profiles"

    ${lib.concatMapStringsSep "\n" (path: ''
      install -Dm644 "${mangoSource}/${path}" "${mangoTarget}/${path}"
    '') staticFiles}

    ${lib.concatMapStringsSep "\n" (path: ''
      install -Dm755 "${mangoSource}/${path}" "${mangoTarget}/${path}"
    '') scriptFiles}

    sed -i \
      -e 's|^cursor_theme = .*|cursor_theme = ${builtins.toJSON runtime.cursor.name}|' \
      -e 's|^cursor_size = .*|cursor_size = ${toString runtime.cursor.size}|' \
      "${mangoTarget}/cursor.toml"

    sed -i \
      -e 's|^GTK_THEME = .*|GTK_THEME = ${builtins.toJSON runtime.gtk.themeSpec}|' \
      -e 's|^XCURSOR_THEME = .*|XCURSOR_THEME = ${builtins.toJSON runtime.cursor.name}|' \
      -e 's|^XCURSOR_SIZE = .*|XCURSOR_SIZE = "${toString runtime.cursor.size}"|' \
      "${mangoTarget}/env.toml"

    sed -i \
      -e 's|@COPYQ_TOGGLE@|${config.home.homeDirectory}/.local/bin/copyq-toggle|g' \
      "${mangoTarget}/bindings.toml"

    # Validate explicitly: config.conf takes precedence over config.toml, and
    # Mango can report invalid options while still returning exit status zero.
    if [[ -x /usr/bin/mango ]]; then
      mango_config_check="$(/usr/bin/mango -p -c "${mangoTarget}/config.toml" 2>&1)" || {
        printf '%s\n' "$mango_config_check" >&2
        exit 1
      }
      if [[ "$mango_config_check" == *'[ERROR]'* || "$mango_config_check" == *'[WARN]'* ]]; then
        printf '%s\n' "$mango_config_check" >&2
        exit 1
      fi
    fi

    # Retire the old entrypoint only after the new tree validates. Keep the
    # user's former files together so config.conf cannot shadow TOML at login.
    mango_pid="''${MANGO_INSTANCE_SIGNATURE:-}"
    mango_pid="''${mango_pid##*/mango-}"
    mango_pid="''${mango_pid%.sock}"
    mango_outdated=0
    if [[ -e "/proc/$mango_pid/exe" && ! /usr/bin/mango -ef "/proc/$mango_pid/exe" ]]; then
      mango_outdated=1
    fi
    mango_legacy_backup=""
    for path in ${
      lib.escapeShellArgs (
        map (lib.replaceStrings [ ".toml" ] [ ".conf" ]) (lib.remove "bindings.toml" staticFiles)
      )
    }; do
      # Keep an existing transition entrypoint across repeated switches.
      if [[ "$path" == config.conf && "$mango_outdated" == 1 && -L "${mangoTarget}/$path" && \
            "$(readlink "${mangoTarget}/$path")" == /proc/"$mango_pid"/root/* ]]; then
        continue
      fi
      if [[ -e "${mangoTarget}/$path" || -L "${mangoTarget}/$path" ]]; then
        if [[ -z "$mango_legacy_backup" ]]; then
          mango_legacy_backup="${config.xdg.stateHome}/mango/config-backups/$(date +%Y%m%d-%H%M%S)-$$"
        fi
        install -dm700 "$mango_legacy_backup/$(dirname "$path")"
        mv "${mangoTarget}/$path" "$mango_legacy_backup/$path"
      fi
    done

    # DMS can reload Mango independently. Preserve the old config while an
    # upgraded compositor is still running, rather than relying on no reload.
    if [[ "$mango_outdated" == 1 && -n "$mango_legacy_backup" && -f "$mango_legacy_backup/config.conf" ]]; then
      ${pkgs.python3}/bin/python3 ${../../files/mango/scripts/legacy-session-config.py} \
        "$mango_legacy_backup" "${mangoTarget}" "$mango_pid" "/run/user/$(id -u)"
    fi

    # Mango keeps bindings in memory. Reload only after all substitutions
    # are complete, so a switch never leaves it using the previous closure.
    if [[ -n "''${MANGO_INSTANCE_SIGNATURE:-}" && -x /usr/bin/mmsg ]]; then
      if [[ /usr/bin/mango -ef "/proc/$mango_pid/exe" ]]; then
        /usr/bin/mmsg dispatch reload_config
      else
        printf '%s\n' 'Mango was upgraded; log out and back in to load the new compositor and TOML configuration.'
      fi
    fi
  '';

  home.file.".local/bin/copyq-toggle" = {
    source = copyqToggle;
    executable = true;
  };

  home.activation.ensureOpenRazerRuntime = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if command -v systemctl >/dev/null 2>&1 && command -v openrazer-daemon >/dev/null 2>&1; then
      systemctl --user daemon-reload >/dev/null 2>&1 || true
      systemctl --user enable --now openrazer-daemon.service >/dev/null 2>&1 || true
    fi
  '';

  xdg.configFile."systemd/user/mango-session.target" = {
    force = true;
    text = ''
      [Unit]
      Description=MangoWC compositor session
      After=graphical-session.target
      BindsTo=graphical-session.target
      Wants=graphical-session.target
    '';
  };

  # A legacy Hyprshell unit can be wanted by graphical-session.target. Its
  # ExecStartPre shell check cannot skip ExecStart, so use a real condition.
  xdg.configFile."systemd/user/hyprshell.service.d/desktop.conf".text = ''
    [Unit]
    ConditionEnvironment=XDG_CURRENT_DESKTOP=Hyprland
  '';
}
