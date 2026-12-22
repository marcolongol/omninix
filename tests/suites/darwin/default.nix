{
  lib,
  inputs,
  evalFlake,
  ...
}: let
  fixture = ./fixture;

  fixtureFlake = extra:
    evalFlake {
      imports = [extra];
      omninix = {
        hostsDir = fixture + "/hosts";
        usersDir = fixture + "/users";
        rolesDir = fixture + "/roles";
        profilesDir = fixture + "/profiles";
        darwinModulesDir = fixture + "/darwin-modules";
        secretsPath = fixture + "/secrets";
        hostSystems.mac = "aarch64-darwin";
      };
    };

  flake = fixtureFlake {};
  mac = flake.darwinConfigurations.mac.config;
  laptop = flake.nixosConfigurations.laptop.config;

  rolesOn = config: lib.attrNames config.roles;
in {
  testHostsSplitBySystem = {
    expr = {
      nixos = lib.attrNames flake.nixosConfigurations;
      darwin = lib.attrNames flake.darwinConfigurations;
    };
    expected = {
      nixos = ["laptop"];
      darwin = ["mac"];
    };
  };

  testRoleHalves = {
    expr = {
      laptop = rolesOn laptop;
      mac = rolesOn mac;
    };
    expected = {
      laptop = ["both" "linux-only"];
      mac = ["both" "mac-only"];
    };
  };

  testSplitRoles = {
    expr = lib.mapAttrs (_: lib.attrNames) (lib.omninix.splitRoles flake.roles);
    expected = {
      nixos = ["both" "linux-only"];
      darwin = ["both" "mac-only"];
    };
  };

  testDarwinModules = {
    expr = {
      applied = mac.system.defaults.dock.autohide;
      exported = lib.attrNames flake.darwinModules;
    };
    expected = {
      applied = true;
      exported = ["dock"];
    };
  };

  testMacUsers = {
    expr = {
      home = mac.users.users.alice.home;
      primaryUser = mac.system.primaryUser;
      homeDirectory = mac.home-manager.users.alice.home.homeDirectory;
      git = mac.home-manager.users.alice.programs.git.enable;
    };
    expected = {
      home = "/Users/alice";
      primaryUser = "alice";
      homeDirectory = "/Users/alice";
      git = true;
    };
  };

  testNoExtraGroupsOnMacs = {
    expr =
      (builtins.tryEval
        (lib.omninix.mkDarwinConfigurations {
          inherit inputs;
          hostSystems.mac = "aarch64-darwin";
          hosts.mac = {
            system.stateVersion = 6;
            omninix.hostUsers.alice = {
              enable = true;
              extraGroups = ["admin"];
            };
          };
        }).mac.config.omninix.activeUsers).success;
    expected = false;
  };

  testMacNamedAndOnItsPlatform = {
    expr = {
      inherit (mac.networking) hostName;
      system = mac.nixpkgs.hostPlatform.system;
    };
    expected = {
      hostName = "mac";
      system = "aarch64-darwin";
    };
  };

  testMacUsesFlakeNixpkgs = {
    expr = "${mac.nixpkgs.source}" == "${inputs.nixpkgs}";
    expected = true;
  };

  testMacDefaultSopsFile = {
    expr = mac.sops.defaultSopsFile;
    expected = fixture + "/secrets/mac.yaml";
  };

  testNoNixDarwinThrows = {
    expr =
      (builtins.tryEval
        (lib.omninix.mkDarwinConfigurations {
          inputs = removeAttrs inputs ["nix-darwin"];
          hostSystems.mac = "aarch64-darwin";
          hosts.mac = {};
        }).mac).success;
    expected = false;
  };

  testUnknownHostAcrossPlatforms = {
    expr = (builtins.tryEval (fixtureFlake {omninix.hostSystems.mca = "aarch64-darwin";}).darwinConfigurations).success;
    expected = false;
  };
}
