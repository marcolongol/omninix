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

  settings = {
    extraRoles = roles;
    extraNixosModules.sops = sops-nix.nixosModules.sops;
  };

  on = {
    roles.sops = {
      enable = true;
      inherit dir;
    };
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
        (evalHosts (removeAttrs settings ["extraNixosModules"] // {hosts.h = on;})).h;
    in
      map (lib.hasPrefix "OmniNix: roles.sops needs sops-nix's module") (failures h);
    expected = [true];
  };
}
