final: prev: {
  desktopSources = final.callPackage ./sources.nix { };
  mark-shot = final.callPackage ./mark-shot.nix { };
  chatgpt = final.callPackage ./chatgpt.nix { };
  meatshell = final.callPackage ./meatshell.nix { };
  misterdownloadmanager = final.callPackage ./misterdownloadmanager.nix { };
  zed-editor-bin = final.callPackage ./zed-editor.nix { };
  ahdg = final.callPackage ./ahdg.nix { };
  nixup = final.callPackage ./nixup.nix { };

  # Backport https://github.com/NixOS/nixpkgs/commit/c6879ce30aa66c4f6da85119e585f7c9988f3741
  # until our pinned nixpkgs includes the release.
  zmx =
    if final.lib.versionOlder prev.zmx.version "1.0.2" then
      prev.zmx.overrideAttrs (old: {
        version = "1.0.2";
        src = old.src.override { hash = "sha256-YMA9t2XhAC8Cror5czFXp88pWl4YJrDgt2DDLwloV6E="; };
      })
    else
      prev.zmx;

  # 0.15.9 fixes extractor crashes with libarchive >= 3.8.10. Keep the
  # upstream test suite enabled until nixos-unstable includes the release.
  # https://github.com/mhx/dwarfs/releases/tag/v0.15.9
  dwarfs =
    if final.lib.versionOlder prev.dwarfs.version "0.15.9" then
      prev.dwarfs.overrideAttrs (old: {
        version = "0.15.9";
        src = final.fetchurl {
          url = "https://github.com/mhx/dwarfs/releases/download/v0.15.9/dwarfs-0.15.9.tar.xz";
          hash = "sha256-ouqvpiZbJm0GrjbHiY0M1A3dREaOXZ6fdtpWjKvXwfU=";
        };
        # Release archives carry their own version metadata.
        cmakeFlags = builtins.filter (
          flag: !final.lib.hasPrefix "-DNIXPKGS_DWARFS_VERSION_OVERRIDE=" flag
        ) old.cmakeFlags;
      })
    else
      prev.dwarfs;

  kdeThemeRuntime = final.symlinkJoin {
    name = "ahdg-kde-theme-runtime";
    paths = [
      final.darkly
      final.kdePackages.breeze
      final.kdePackages.plasma-integration
    ];
  };

  # Add runtime theme/audio plugins without rebuilding cached applications.
  copyq = final.symlinkJoin {
    name = "copyq-kde-${prev.copyq.version}";
    paths = [ prev.copyq ];
    nativeBuildInputs = [ final.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/copyq" \
        --prefix QT_PLUGIN_PATH : "${final.kdeThemeRuntime}/lib/qt-6/plugins"
    '';
    inherit (prev.copyq) version meta;
  };

  songrec = final.symlinkJoin {
    name = "songrec-${prev.songrec.version}";
    paths = [ prev.songrec ];
    nativeBuildInputs = [ final.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/songrec" \
        --prefix LD_LIBRARY_PATH : "${final.lib.makeLibraryPath [ final.alsa-lib-with-plugins ]}"
    '';
    inherit (prev.songrec) version meta;
  };
}
