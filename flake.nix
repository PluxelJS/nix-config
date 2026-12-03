{
  description = "Portable Home Manager setup for an Arch-family workstation";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dev-runtime = {
      url = "github:PluxelJS/dev-runtime";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixgl = {
      url = "github:nix-community/nixGL";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      agenix,
      nixgl,
      dev-runtime,
      ...
    }:
    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;
      profiles = builtins.fromJSON (builtins.readFile ./profiles.json);
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
        overlays = [
          (import ./pkgs)
          (final: _: {
            dev-runtime = dev-runtime.packages.${system}.dev-runtime;
          })
        ];
      };
      mkHome =
        {
          profile,
          username,
          homeDirectory,
          extraModules ? [ ],
        }:
        home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = {
            inherit agenix nixgl;
          };
          modules = [
            agenix.homeManagerModules.default
            dev-runtime.homeManagerModules.default
            ./home/default.nix
            {
              ahdg.profile = profile;
              home = {
                inherit username homeDirectory;
              };
            }
          ]
          ++ extraModules;
        };
      requiredEnv =
        name:
        let
          value = builtins.getEnv name;
        in
        if value != "" then value else throw "portable outputs require --impure so ${name} is available";
      mkCurrentHome =
        profile:
        let
          localModule = requiredEnv "HOME" + "/.config/ahdg/home.nix";
        in
        mkHome {
          inherit profile;
          username = requiredEnv "USER";
          homeDirectory = requiredEnv "HOME";
          extraModules = lib.optional (builtins.pathExists localModule) localModule;
        };
    in
    {
      # Let bootstrap run the Home Manager CLI from this flake's lock file
      # instead of fetching an unrelated latest release during first setup.
      packages.${system} = {
        home-manager = home-manager.packages.${system}.home-manager;
        inherit (pkgs)
          ahdg
          chatgpt
          mark-shot
          meatshell
          misterdownloadmanager
          dev-runtime
          nixup
          zmx
          ;
        zed-editor = pkgs.zed-editor-bin;
      };

      lib.mkHomeConfiguration = mkHome;
      formatter.${system} = pkgs.nixfmt-tree;
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.nixfmt
          pkgs.shellcheck
          pkgs.git
          pkgs.gh
          pkgs.go
          (pkgs.python3.withPackages (ps: [ ps.tomlkit ]))
        ];
      };

      # Fixed accounts exercise shared profiles without importing machine-local
      # overrides or requiring --impure in CI.
      checks.${system} = lib.mapAttrs' (
        profile: _:
        lib.nameValuePair "home-${profile}"
          (mkHome {
            inherit profile;
            username = "check";
            homeDirectory = "/home/check";
          }).activationPackage
      ) profiles;

      homeModules.default = ./home/default.nix;
      homeModules.n2n = ./home/modules/n2n.nix;

      homeConfigurations = lib.mapAttrs' (
        profile: preset: lib.nameValuePair preset.flake (mkCurrentHome profile)
      ) profiles;
    };
}
