{ config, lib, ... }:
let
  ideLib = import ./lib.nix { inherit config lib; };

  jetbrainsBasePersistDirs = [
    ".cache"
    ".java"
    ".local"
  ];

  jetbrainsEnv = ideLib.toolEnv // {
    FLATPAK_IDE_ENV = "1";
    GTK_IM_MODULE = "";
    QT_IM_MODULE = "";
    QT_IM_MODULES = "wayland";
    SHELL = ideLib.profileZsh;
    XMODIFIERS = "";
  };

  jetbrainsBaseOverrideArgs = ideLib.mkOverrideArgs {
    sockets = [ "wayland" ];
    talkNames = ideLib.sharedSecretTalkNames;
    noSockets = [
      "x11"
      "fallback-x11"
      "ssh-auth"
      "gpg-agent"
    ];
    noFilesystems = [ "host" ];
    filesystems = ideLib.sharedFilesystems;
    persists = jetbrainsBasePersistDirs;
    env = jetbrainsEnv;
  };
in
lib.mkIf config.ahdg.features.flatpak {
  home.activation.manageFlatpakJetbrainsOverrides =
    lib.hm.dag.entryAfter [ "prepareFlatpakIdeToolHomes" ]
      ''
            if command -v flatpak >/dev/null 2>&1; then
              apply_jetbrains_override() {
                local app_id="$1"
                local app_dir='${ideLib.homeDir}/.var/app/'"$app_id"
                local app_cache_dir="$app_dir/cache"
                local app_data_dir="$app_dir/data"
                local override_args=(
        ${ideLib.renderShellArrayItems jetbrainsBaseOverrideArgs}
                )
                local base_path_entries=(
        ${ideLib.renderShellArrayItems ideLib.basePathEntries}
                )
                local path_entries=(
        ${ideLib.renderShellArrayItems ideLib.toolPathEntries}
                  "$app_data_dir/node_modules/bin"
                  "$app_data_dir/pnpm"
                )

                case "$app_id" in
                  com.jetbrains.DataSpell*|com.jetbrains.PyCharm*)
                    path_entries+=("$app_data_dir/uv/bin")
                    ;;
                esac

                path_entries+=("''${base_path_entries[@]}")

                local path_value
                path_value="$(IFS=:; printf '%s' "''${path_entries[*]}")"
                mkdir -p "$app_cache_dir/cargo-target"
                override_args+=("--env=CARGO_TARGET_DIR=$app_cache_dir/cargo-target")
                override_args+=("--env=PATH=$path_value")

                flatpak override --user --reset "$app_id"
                flatpak override --user "''${override_args[@]}" "$app_id"
              }

              while IFS= read -r app_id; do
                [[ -n "$app_id" ]] || continue
                apply_jetbrains_override "$app_id"
              done < <(flatpak list --app --columns=application 2>/dev/null | grep '^com\.jetbrains\.' || true)
            fi
      '';
}
