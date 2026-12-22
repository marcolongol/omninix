{fleet}: {
  config,
  lib,
  inputs,
  ...
}: let
  inherit (config.omninix) activeUsers;
in {
  config = lib.mkIf (activeUsers != []) {
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;

      extraSpecialArgs = {inherit inputs;};

      users = lib.genAttrs activeUsers (name: {
        imports = fleet.homeModulesFor name ++ [../home/persistence-host.nix];
      });
    };
  };
}
