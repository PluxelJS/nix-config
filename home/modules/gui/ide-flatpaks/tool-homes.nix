{ config, lib, ... }:
let
  ideLib = import ./lib.nix { inherit config lib; };
in
lib.mkIf config.ahdg.features.flatpak {
  home.activation.prepareFlatpakIdeToolHomes =
    lib.hm.dag.entryAfter [ "prepareFlatpakIdeHostCodexConfig" "prepareMise" ]
      ''
        mkdir -p ${lib.escapeShellArgs (map (path: "${ideLib.homeDir}/${path}") ideLib.hostToolHomeDirs)}
      '';
}
