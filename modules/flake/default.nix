{inputs, ...}: let
  lib = import ../../lib {inherit inputs;};

  flakeModule = lib.modules.importApply ../flake-parts {omninixLib = lib.omninix;};
in {
  # By path, not via self.flakeModules: imports are needed before `self`
  # exists.
  imports = [flakeModule];

  flake = {
    flakeModules.default = flakeModule;

    lib.discover = lib.omninix.discoverNixFiles ["default.nix"];

    templates = {
      default = {
        path = ../../templates/default;
        description = "A fleet: one host, one user, a role, a profile and secrets";
      };
      host = {
        path = ../../templates/host;
        description = "A NixOS host (into hosts/<name>)";
      };
      darwin-host = {
        path = ../../templates/darwin-host;
        description = "A Mac (into hosts/<name>)";
      };
      user = {
        path = ../../templates/user;
        description = "A user (into users/<name>)";
      };
      role = {
        path = ../../templates/role;
        description = "A role (into roles/<name>)";
      };
      profile = {
        path = ../../templates/profile;
        description = "A profile (into profiles/<name>)";
      };
    };
  };

  perSystem = {pkgs, ...}: {
    formatter = pkgs.alejandra;
  };
}
