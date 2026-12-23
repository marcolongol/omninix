{
  lib,
  inputs,
  evalHosts,
  failures,
  ...
}: let
  dir = ./fixture;
  inherit (inputs) self sops-nix;

  roles = {inherit (self.roles) sops;};
  profiles = {inherit (self.profiles) sops;};

  settings = {
    extraRoles = roles;
    extraProfiles = profiles;
    extraNixosModules.sops = sops-nix.nixosModules.sops;
    extraHomeModules.sops = sops-nix.homeManagerModules.sops;
    users.alice.profiles.sops = {
      enable = true;
      inherit dir;
    };
  };

  on = {
    roles.sops = {
      enable = true;
      inherit dir;
    };
    omninix.hostUsers.alice.enable = true;
  };

  hosts = evalHosts (settings
    // {
      hosts = {
        laptop = on;
        # No file of its own.
        desktop = {
          imports = [on];
          sops.secrets.wifi_psk.owner = "wifi";
        };
        off = {};
        override = {
          imports = [on];
          networking.hostName = "laptop";
          sops.defaultSopsFile = dir + "/shared.yaml";
        };
      };
    });
in {
  testHostFile = {
    expr = {
      laptop = hosts.laptop.sops.defaultSopsFile;
      desktop = (builtins.tryEval hosts.desktop.sops.defaultSopsFile).success;
      override = hosts.override.sops.defaultSopsFile;
    };
    expected = {
      laptop = dir + "/laptop.yaml";
      desktop = false;
      override = dir + "/shared.yaml";
    };
  };

  testSharedSecrets = {
    expr = {
      names = lib.attrNames hosts.laptop.sops.secrets;
      inherit (hosts.desktop.sops.secrets.wifi_psk) owner sopsFile;
    };
    expected = {
      names = ["shared-secret" "wifi_psk"];
      owner = "wifi";
      sopsFile = dir + "/shared.yaml";
    };
  };

  testOffDoesNothing = {
    expr = hosts.off.sops.secrets;
    expected = {};
  };

  testUserFile = {
    expr = {
      host = hosts.laptop.home-manager.users.alice.sops.defaultSopsFile;
      standalone =
        (lib.omninix.mkHomeConfigurations {
          inherit inputs;
          inherit (settings) extraProfiles extraHomeModules users;
        }).alice.config.sops.defaultSopsFile;
    };
    expected = {
      host = dir + "/users/alice.yaml";
      standalone = dir + "/users/alice.yaml";
    };
  };

  testMac = {
    expr =
      (lib.omninix.mkDarwinConfigurations {
        inherit inputs;
        extraRoles = roles;
        extraDarwinModules.sops = sops-nix.darwinModules.sops;
        hostSystems.laptop = "aarch64-darwin";
        hosts.laptop = {
          system.stateVersion = 7;
          roles.sops = on.roles.sops;
        };
      }).laptop.config.sops.defaultSopsFile;
    expected = dir + "/laptop.yaml";
  };

  testNeedsSopsNix = {
    expr = let
      h =
        (evalHosts (removeAttrs settings ["extraNixosModules" "extraHomeModules"] // {hosts.h = on;})).h;
    in {
      host = map (lib.hasPrefix "OmniNix: roles.sops needs sops-nix's module") (failures h);
      home = map (lib.hasPrefix "OmniNix: profiles.sops needs sops-nix's Home Manager module") (failures h.home-manager.users.alice);
    };
    expected = {
      host = [true];
      home = [true];
    };
  };
}
