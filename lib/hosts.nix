{lib}: let
  platforms = {
    nixos = {
      name = "nixos";
      hostsOf = fleet: fleet.nixosHosts;
      build = inputs: inputs.nixpkgs.lib.nixosSystem;
      core = ../modules/nixos;
      secrets = ../modules/nixos/secrets.nix;
      sopsModule = inputs: inputs.sops-nix.nixosModules.sops;
      homeManagerModule = inputs: inputs.home-manager.nixosModules.home-manager;
      extraModules = _: [];
    };

    darwin = {
      name = "darwin";
      hostsOf = fleet: fleet.darwinHosts;
      build = inputs: inputs.nix-darwin.lib.darwinSystem;
      core = ../modules/darwin;
      secrets = ../modules/darwin/secrets.nix;
      sopsModule = inputs: inputs.sops-nix.darwinModules.sops;
      homeManagerModule = inputs: inputs.home-manager.darwinModules.home-manager;
      # nix-darwin uses its own nixpkgs input unless told otherwise.
      extraModules = inputs: [
        {
          nixpkgs.source = inputs.nixpkgs;
          nixpkgs.flake.source = inputs.nixpkgs.outPath;
        }
      ];
    };
  };

  hostEvalArgs = platform: fleet: hostName: host: let
    inputs = fleet.inputsFor hostName;
  in {
    inherit inputs;
    specialArgs = {inherit hostName inputs;};
    modules =
      [
        host
        platform.core
        {
          networking.hostName = lib.mkDefault hostName;
          nixpkgs.hostPlatform = lib.mkDefault (fleet.systemOf hostName);
        }
        (lib.omninix.nixpkgsModule {inherit (fleet) overlays allowUnfree;})
        (lib.modules.importApply ../modules/shared/info.nix {
          omninixRevision = lib.omninix.revision;
          omninixPackages = lib.omninix.ownPackages;
        })
      ]
      ++ platform.extraModules inputs
      ++ fleet.hostModules.${platform.name}
      ++ lib.optionals (inputs ? sops-nix) [
        (platform.sopsModule inputs)
        (lib.modules.importApply platform.secrets {inherit fleet;})
      ]
      ++ lib.optionals (inputs ? home-manager) [
        (platform.homeManagerModule inputs)
        (lib.modules.importApply ../modules/shared/home-manager.nix {inherit fleet;})
      ];
  };

  mkHostConfigurations = platform: settings: let
    fleet = lib.omninix.mkFleet settings;
    build = hostName: host: let
      args = hostEvalArgs platform fleet hostName host;
    in
      platform.build args.inputs {inherit (args) specialArgs modules;};
  in
    lib.omninix.check fleet (lib.mapAttrs build (platform.hostsOf fleet));
in {
  mkNixosConfigurations = mkHostConfigurations platforms.nixos;
  mkDarwinConfigurations = mkHostConfigurations platforms.darwin;
  nixosHostEvalArgs = settings: hostEvalArgs platforms.nixos (lib.omninix.mkFleet settings);
}
