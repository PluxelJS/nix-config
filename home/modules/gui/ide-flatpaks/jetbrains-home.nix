{
  config,
  lib,
  pkgs,
  ...
}:
let
  ideLib = import ./lib.nix { inherit config lib; };
in
lib.mkIf config.ahdg.features.flatpak {
  home.activation.prepareFlatpakIdeHostCodexConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    mkdir -p '${ideLib.homeDir}/.codex'
    touch '${ideLib.homeDir}/.codex/config.toml'
  '';

  home.activation.prepareFlatpakIdeCodexHomes =
    lib.hm.dag.entryAfter
      [
        "manageFlatpakCodeStudioOverride"
        "manageFlatpakJetbrainsOverrides"
      ]
      ''
        run ${pkgs.python3}/bin/python3 ${../../../files/gui/ide-codex-home.py} ${lib.escapeShellArg ideLib.homeDir}
      '';

  home.activation.prepareJetbrainsXdgState =
    lib.hm.dag.entryAfter
      [
        "manageFlatpakJetbrainsOverrides"
      ]
      ''
        while IFS= read -r app_dir; do
          [[ -n "$app_dir" ]] || continue
          mkdir -p \
            "$app_dir/config/JetBrains" \
            "$app_dir/data/JetBrains" \
            "$app_dir/cache/JetBrains"
        done < <(find "${ideLib.homeDir}/.var/app" -maxdepth 1 -mindepth 1 -type d -name 'com.jetbrains.*' 2>/dev/null | sort)
      '';

  home.activation.createJetbrainsHostHomeViews =
    lib.hm.dag.entryAfter
      [
        "prepareFlatpakIdeCodexHomes"
        "prepareJetbrainsXdgState"
      ]
      ''
        create_home_view() {
          local app_dir="$1"
          local view_dir="$app_dir/home"

          mkdir -p "$view_dir/.local"

          link_view_path() {
            local link_path="$1"
            local target="$2"

            if [[ -L "$link_path" ]]; then
              if [[ "$(readlink "$link_path")" == "$target" ]]; then
                return
              fi
              rm -f "$link_path"
            elif [[ -e "$link_path" ]]; then
              return
            fi

            ln -s "$target" "$link_path"
          }

          link_view_path "$view_dir/.config" "../config"
          link_view_path "$view_dir/.cache" "../cache"
          link_view_path "$view_dir/.java" "../.java"
          link_view_path "$view_dir/.codex" "../.local/share/codex"
          link_view_path "$view_dir/.local/share" "../../data"
          link_view_path "$view_dir/.local/state" "../../.local/state"
        }

        while IFS= read -r app_dir; do
          [[ -n "$app_dir" ]] || continue
          create_home_view "$app_dir"
        done < <(find "${ideLib.homeDir}/.var/app" -maxdepth 1 -mindepth 1 -type d -name 'com.jetbrains.*' 2>/dev/null | sort)
      '';
}
