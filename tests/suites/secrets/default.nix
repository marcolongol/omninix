{
  lib,
  inputs,
  evalHosts,
  failures,
  ...
}: let
  secrets = ./secrets;

  enable = names: {omninix.hostUsers = lib.genAttrs names (_: {enable = true;});};

  hosts = evalHosts {
    hosts = {
      laptop = enable ["alice"];
      desktop = enable ["alice" "bob"];
    };
    secretsPath = secrets;
  };
  inherit (hosts) laptop desktop;

  isDefined = host: path:
    (lib.attrByPath path {}
      (lib.omninix.mkNixosConfigurations {
        inherit inputs;
        hosts.${host} = {system.stateVersion = "26.11";};
        secretsPath = secrets;
      }).${
        host
      }.options).isDefined;
in {
  testUserPasswordSecret = {
    expr = {inherit (laptop.sops.secrets.user-password-alice) sopsFile key neededForUsers;};
    expected = {
      sopsFile = secrets + "/users/alice.yaml";
      key = "hashed-password";
      neededForUsers = true;
    };
  };

  testUserPasswordWired = {
    expr = {
      file = laptop.users.users.alice.hashedPasswordFile;
      failures = failures laptop;
    };
    expected = {
      file = laptop.sops.secrets.user-password-alice.path;
      failures = [];
    };
  };

  testUserWithoutSecret = {
    expr = {
      secret = desktop.sops.secrets ? user-password-bob;
      failures = map (lib.hasInfix "bob") (failures desktop);
    };
    expected = {
      secret = false;
      failures = [true];
    };
  };

  testHostDefaultSopsFile = {
    expr = {
      laptop = laptop.sops.defaultSopsFile;
      desktop = isDefined "desktop" ["sops" "defaultSopsFile"];
    };
    expected = {
      laptop = secrets + "/laptop.yaml";
      desktop = false;
    };
  };

  testHostCanOverrideDefaultSopsFile = {
    expr =
      (evalHosts {
        hosts.laptop = {sops.defaultSopsFile = ./secrets/users/alice.yaml;};
        secretsPath = secrets;
      }).laptop.sops.defaultSopsFile;
    expected = ./secrets/users/alice.yaml;
  };

  testHomeDefaultSopsFile = {
    expr = {
      host = laptop.home-manager.users.alice.sops.defaultSopsFile;
      standalone =
        (lib.omninix.mkHomeConfigurations {
          inherit inputs;
          users.alice = {};
          secretsPath = secrets;
        }).alice.config.sops.defaultSopsFile;
    };
    expected = {
      host = secrets + "/users/alice.yaml";
      standalone = secrets + "/users/alice.yaml";
    };
  };

  testSopsWithoutSecretsPath = {
    expr = let
      c = (evalHosts {hosts.h = enable ["alice"] // {users.users.alice.hashedPassword = "$y$fake";};}).h;
    in {
      host = c ? sops;
      home = c.home-manager.users.alice ? sops;
    };
    expected = {
      host = true;
      home = true;
    };
  };

  testSecretsPathWithoutSopsThrows = {
    expr =
      (builtins.tryEval (evalHosts {
        hosts.laptop = {};
        secretsPath = secrets;
        inputs = removeAttrs inputs ["sops-nix"];
      })).success;
    expected = false;
  };

  testSharedFile = {
    expr = {
      laptop = laptop.omninix.secrets.shared;
      desktop = desktop.omninix.secrets.shared;
      without =
        (evalHosts {
          hosts.h = {};
          secretsPath = secrets + "/users";
        }).h.omninix.secrets.shared;
    };
    expected = {
      laptop = secrets + "/shared.yaml";
      desktop = secrets + "/shared.yaml";
      without = null;
    };
  };

  testSharedSecretsDeclared = {
    expr = lib.mapAttrs (_: c: {
      names = lib.attrNames (lib.filterAttrs (n: _: !(lib.hasPrefix "user-password-" n)) c.sops.secrets);
      file = c.sops.secrets.wifi_psk.sopsFile;
    }) {inherit laptop desktop;};
    expected = let
      on = {
        names = ["shared-secret" "wifi_psk"];
        file = secrets + "/shared.yaml";
      };
    in {
      laptop = on;
      desktop = on;
    };
  };

  testSharedSecretCustomised = {
    expr = let
      c =
        (evalHosts {
          hosts.h.sops.secrets.wifi_psk.owner = "wifi";
          secretsPath = secrets;
        }).h;
    in {inherit (c.sops.secrets.wifi_psk) owner sopsFile;};
    expected = {
      owner = "wifi";
      sopsFile = secrets + "/shared.yaml";
    };
  };

  testSopsKeys = {
    expr = lib.omninix.sopsKeys (secrets + "/shared.yaml");
    expected = ["shared-secret" "wifi_psk"];
  };
}
