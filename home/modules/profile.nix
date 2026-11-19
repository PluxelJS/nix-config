{ config, lib, ... }:
let
  types = lib.types;
  cfg = config.ahdg;
  profiles = builtins.fromJSON (builtins.readFile ../../profiles.json);
  profileFeaturePresets = lib.mapAttrs (_: preset: preset.features) profiles;
  featureDescriptions = {
    fastfetch = "fastfetch and its asset bundle";
    ghostty = "Ghostty terminal integration";
    desktopXdg = "desktop MIME defaults, user dirs, and terminal registration";
    fonts = "font packages and fontconfig policy";
    gui = "desktop themes, applications, and the KDE user runtime";
    localsend = "LocalSend and its CachyOS host integration";
    devRuntime = "rootless Podman development services";
    portal = "xdg-desktop-portal integration";
    flatpak = "global Flatpak host integration";
    graphics = "nixGL-based graphics wrappers";
    themeRuntime = "mutable theme runtime files such as DMS-managed Ghostty colors";
  };
  # Keep marker ordering stable; operators and tests can compare the presets.
  featureNames = profiles.desktop.features;

  featureOptionType = types.enum featureNames;
  presetFeatures = profileFeaturePresets.${cfg.profile};

  enabledFeatures = builtins.filter (feature: cfg.features.${feature}) featureNames;

  deploymentName =
    if cfg.profile == "desktop" && enabledFeatures == profileFeaturePresets.desktop then
      "desktop"
    else if cfg.profile == "shell" && enabledFeatures == profileFeaturePresets.shell then
      "shell"
    else if cfg.profile == "shell" && enabledFeatures == [ ] then
      "shell-minimal"
    else if cfg.profile == "container" && enabledFeatures == [ ] then
      "container"
    else if cfg.profile == "container" && enabledFeatures == [ "fonts" ] then
      "container-fonts"
    else
      "${cfg.profile}-custom";
in
{
  options.ahdg = {
    profile = lib.mkOption {
      type = types.enum (builtins.attrNames profiles);
      default = "desktop";
      description = ''
        High-level deployment profile. `desktop` enables the full local GUI
        stack, `shell` keeps only the shell/tooling stack plus fonts, and
        `container` strips it down even further.
      '';
    };

    extraFeatures = lib.mkOption {
      type = types.listOf featureOptionType;
      default = [ ];
      example = [ "fonts" ];
      description = ''
        Extra capability toggles to layer onto the selected base profile
        without copying the whole profile definition.
      '';
    };

    disabledFeatures = lib.mkOption {
      type = types.listOf featureOptionType;
      default = [ ];
      example = [ "fonts" ];
      description = ''
        Capability toggles to subtract from the selected base profile. This is
        mainly useful for minimal shell/container deployments.
      '';
    };

    deploymentName = lib.mkOption {
      type = types.str;
      readOnly = true;
      description = "Resolved deployment label after applying feature overrides.";
    };

    features = lib.mapAttrs (_: lib.mkEnableOption) featureDescriptions;
  };

  config = {
    ahdg = {
      inherit deploymentName;

      features = lib.genAttrs featureNames (
        feature:
        lib.mkDefault (
          (builtins.elem feature presetFeatures || builtins.elem feature cfg.extraFeatures)
          && !(builtins.elem feature cfg.disabledFeatures)
        )
      );
    };

    assertions = [
      {
        assertion = lib.intersectLists cfg.extraFeatures cfg.disabledFeatures == [ ];
        message = "A feature cannot be present in both ahdg.extraFeatures and ahdg.disabledFeatures.";
      }
      {
        assertion = !cfg.features.flatpak || cfg.features.gui;
        message = "Flatpak host integration requires the GUI theme stack.";
      }
      {
        assertion = !cfg.features.portal || cfg.features.gui;
        message = "Portal integration requires the GUI theme stack.";
      }
      {
        assertion = !cfg.features.localsend || (cfg.features.gui && cfg.features.graphics);
        message = "LocalSend on CachyOS requires the GUI and nixGL graphics features.";
      }
      {
        assertion = !cfg.features.themeRuntime || cfg.features.ghostty;
        message = "Mutable theme runtime support currently only applies to Ghostty.";
      }
      {
        assertion = !cfg.features.ghostty || cfg.features.graphics;
        message = "Ghostty on Arch should keep nixGL graphics integration enabled.";
      }
    ];

    home.sessionVariables = {
      AHDG_PROFILE = deploymentName;
      AHDG_BASE_PROFILE = cfg.profile;
      AHDG_ENABLED_FEATURES = lib.concatStringsSep ":" enabledFeatures;
    };

    xdg.configFile."ahdg/profile".text = "${deploymentName}\n";
    xdg.configFile."ahdg/base-profile".text = "${cfg.profile}\n";
    xdg.configFile."ahdg/enabled-features".text =
      lib.concatStringsSep "\n" enabledFeatures + lib.optionalString (enabledFeatures != [ ]) "\n";
  };
}
