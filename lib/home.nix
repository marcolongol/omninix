{lib}: let
  mkHomeConfigurations = settings: let
    fleet = lib.omninix.mkFleet settings;

    build = name: _: let
      system = fleet.userSystemOf name;
      inputs = fleet.userInputsFor name;
    in
      inputs.home-manager.lib.homeManagerConfiguration {
        pkgs = inputs.nixpkgs.legacyPackages.${system};
        extraSpecialArgs = {inherit inputs;};
        modules =
          fleet.homeModulesFor name
          ++ [
            (lib.omninix.nixpkgsModule {inherit (fleet) overlays allowUnfree;})
            {
              home.username = lib.mkDefault name;
              home.homeDirectory = lib.mkDefault (
                if name == "root"
                then "/root"
                else if lib.hasSuffix "-darwin" system
                then "/Users/${name}"
                else "/home/${name}"
              );
            }
          ];
      };
  in
    lib.omninix.check fleet (lib.mapAttrs build fleet.users);
in {
  inherit mkHomeConfigurations;
}
