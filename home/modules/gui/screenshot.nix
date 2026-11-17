{
  config,
  lib,
  pkgs,
  ...
}:
let
  guiLib = import ./lib.nix { inherit lib; };
  defaults = ../../files/mark-shot/config.toml;
  configDirectory = "${config.xdg.configHome}/mark-shot";
in
lib.mkIf config.ahdg.features.gui {
  home.packages = [ pkgs.mark-shot ];

  # Mark Shot's settings and OCR installer write local state. Existing Qt JSON
  # preferences remain supported upstream; seed native TOML only on first use.
  home.activation.seedMarkShotConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    ${guiLib.materializeRuntimePaths {
      files = [
        "${configDirectory}/config.toml"
        "${configDirectory}/config.json"
      ];
    }}
    if [[ ! -e ${lib.escapeShellArg "${configDirectory}/config.toml"} && \
      ! -e ${lib.escapeShellArg "${configDirectory}/config.json"} ]]; then
      install -Dm644 ${defaults} ${lib.escapeShellArg "${configDirectory}/config.toml"}
    fi
  '';
}
