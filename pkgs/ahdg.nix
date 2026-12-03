{
  lib,
  runCommand,
  makeWrapper,
  coreutils,
  findutils,
  python3,
  nix,
  nixup,
  usage,
}:
runCommand "ahdg"
  {
    nativeBuildInputs = [
      makeWrapper
      usage
    ];
    meta = {
      description = "Interactive maintenance shell for this workstation";
      mainProgram = "ahdg";
      platforms = lib.platforms.linux;
    };
  }
  ''
    install -Dm644 ${../home/files/bin/ahdg} "$out/share/ahdg/ahdg"
    spec="$out/share/ahdg/ahdg.usage.kdl"
    install -Dm644 ${../home/files/bin/ahdg.usage.kdl} "$spec"
    usage lint "$spec"
    mkdir -p "$out/share/zsh/site-functions" "$out/share/bash-completion/completions"
    usage generate completion -f "$spec" zsh ahdg > "$out/share/zsh/site-functions/_ahdg"
    usage generate completion -f "$spec" bash ahdg > "$out/share/bash-completion/completions/ahdg"
    makeWrapper ${python3}/bin/python3 "$out/bin/ahdg" \
      --add-flags "$out/share/ahdg/ahdg" \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils
          findutils
          nix
          nixup
          usage
        ]
      }
  ''
