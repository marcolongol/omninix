# flakeModules.default: a consumer flake points omninix.*Dir at its
# directories and gets its fleet, with the pieces exported.
{
  lib,
  inputs,
  evalFlake,
  ...
}: let
  fixture = ./fixture;

  settings = {
    hostsDir = fixture + "/hosts";
    usersDir = fixture + "/users";
    rolesDir = fixture + "/roles";
    profilesDir = fixture + "/profiles";
    nixosModulesDir = fixture + "/nixos-modules";
    homeModulesDir = fixture + "/home-modules";
  };

  # The fixture flake, plus `extra` (more modules or settings).
  fixtureFlake = extra:
    evalFlake {
      imports = [extra];
      omninix = settings;
    };

  flake = fixtureFlake {};
  laptop = flake.nixosConfigurations.laptop.config;
in {
  testOutputs = {
    expr = {
      hosts = lib.attrNames flake.nixosConfigurations;
      homes = lib.attrNames flake.homeConfigurations;
    };
    expected = {
      hosts = ["laptop"];
      homes = ["alice"];
    };
  };

  # The pieces are exported for other flakes, as paths.
  testExports = {
    expr = lib.mapAttrs (_: lib.attrNames) {inherit (flake) roles profiles nixosModules homeModules;};
    expected = {
      roles = ["docker"];
      profiles = ["git"];
      nixosModules = ["motd"];
      homeModules = ["editor"];
    };
  };

  # Roles and always-on NixOS modules reach the host.
  testHostGetsRolesAndModules = {
    expr = {
      docker = laptop.virtualisation.docker.enable;
      motd = laptop.users.motd;
    };
    expected = {
      docker = true;
      motd = "managed by OmniNix";
    };
  };

  # Profiles and always-on home modules reach both kinds of home.
  testHomesGetProfilesAndModules = {
    expr =
      lib.mapAttrs (_: c: {
        git = c.programs.git.enable;
        editor = c.home.sessionVariables.EDITOR;
      }) {
        host = laptop.home-manager.users.alice;
        standalone = flake.homeConfigurations.alice.config;
      };
    expected = {
      host = {
        git = true;
        editor = "vim";
      };
      standalone = {
        git = true;
        editor = "vim";
      };
    };
  };

  testSystemsForwarded = {
    expr = let
      f = fixtureFlake {
        omninix = {
          hostSystems.laptop = "aarch64-linux";
          userSystems.alice = "aarch64-darwin";
        };
      };
    in {
      host = f.nixosConfigurations.laptop.config.nixpkgs.hostPlatform.system;
      home = f.homeConfigurations.alice.config.home.homeDirectory;
    };
    expected = {
      host = "aarch64-linux";
      home = "/Users/alice";
    };
  };

  # hostInputs / userInputs reach the builders: a misspelt name is caught
  # there.
  testInputsForwarded = {
    expr = {
      host = (builtins.tryEval (fixtureFlake {omninix.hostInputs.lpatop = {};}).nixosConfigurations).success;
      home = (builtins.tryEval (fixtureFlake {omninix.userInputs.alcie = {};}).homeConfigurations).success;
    };
    expected = {
      host = false;
      home = false;
    };
  };

  # A flake that sets no directories gets no fleet, and no stray outputs.
  testNothingConfigured = {
    expr = let
      f = evalFlake {};
    in {
      hosts = f.nixosConfigurations;
      hasHomes = f ? homeConfigurations;
    };
    expected = {
      hosts = {};
      hasHomes = false;
    };
  };

  # A flake with no hosts and no users only shares its pieces: nothing is
  # built, so its home pieces need no home-manager input. evalFlake always
  # passes every input, hence the mkFlake call.
  testNoHostsNeedsNoHomeManager = {
    expr = let
      f = inputs.flake-parts.lib.mkFlake {inputs = removeAttrs inputs ["home-manager"];} {
        imports = [inputs.self.flakeModules.default];
        systems = ["x86_64-linux"];
        omninix = {inherit (settings) profilesDir homeModulesDir;};
      };
    in {
      hosts = f.nixosConfigurations;
      exports = lib.mapAttrs (_: lib.attrNames) {inherit (f) profiles homeModules;};
    };
    expected = {
      hosts = {};
      exports = {
        profiles = ["git"];
        homeModules = ["editor"];
      };
    };
  };

  # A flake's own nixosModules entry replaces the discovered one of the same
  # name instead of merging into it. The export is checked by evaluating it
  # against a stand-in option.
  testOwnNixosModuleWins = {
    expr =
      (lib.evalModules {
        modules = [
          {options.users.motd = lib.mkOption {type = lib.types.str;};}
          (fixtureFlake {flake.nixosModules.motd = {users.motd = "mine";};}).nixosModules.motd
        ];
      }).config.users.motd;
    expected = "mine";
  };
}
