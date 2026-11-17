{
  lib,
  stdenvNoCC,
  desktopSources,
  autoPatchelfHook,
  makeWrapper,
  stdenv,
  fontconfig,
  openssl,
  libxkbcommon,
  libxcb,
  pipewire,
  libva,
  libgbm,
}:
stdenvNoCC.mkDerivation {
  pname = "mark-shot";
  inherit (desktopSources.mark-shot) version src;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    fontconfig
    openssl
    libxkbcommon
    libxcb
    pipewire
    libva
    libgbm
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -r usr/. "$out/"
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram "$out/bin/mark-shot" \
      --prefix PATH : "${lib.makeBinPath [ fontconfig ]}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ stdenv.cc.cc.lib ]}"
  '';
  # The native OCR installer verifies upstream library bytes. Keep its files
  # intact and supply the C++ runtime for dlopen through the launcher above.

  meta = {
    description = "Native screenshot, annotation, OCR and screen recording tool";
    homepage = "https://github.com/jswysnemc/mark-shot";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "mark-shot";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
