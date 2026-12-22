{
  lib,
  evalHosts,
  failures,
  ...
}: let
  host = module: (evalHosts {hosts.test = module;}).test;

  alice = extra: {omninix.hostUsers.alice = {enable = true;} // extra;};
  withPassword = {users.users.alice.hashedPassword = "$y$fake";};
in {
  testActiveUsersAreTheEnabledOnes = {
    expr =
      (host {
        omninix.hostUsers = {
          alice.enable = true;
          bob.enable = false;
        };
      }).omninix.activeUsers;
    expected = ["alice"];
  };

  testActiveUserIsANormalUser = {
    expr = (host (alice {})).users.users.alice.isNormalUser;
    expected = true;
  };

  testNoGroupsByDefault = {
    expr = (host (alice {})).users.users.alice.extraGroups;
    expected = [];
  };

  testHostWideAndPerUserGroups = {
    expr =
      (host {
        imports = [(alice {extraGroups = ["wheel"];})];
        omninix.defaultUserGroups = ["networkmanager"];
      }).users.users.alice.extraGroups;
    expected = ["networkmanager" "wheel"];
  };

  testMutableUsersOffWithActiveUsers = {
    expr = (host (alice {})).users.mutableUsers;
    expected = false;
  };

  testMutableUsersCanBeTurnedBackOn = {
    expr =
      (host {
        imports = [(alice {})];
        users.mutableUsers = true;
      }).users.mutableUsers;
    expected = true;
  };

  testMutableUsersUntouchedWithoutUsers = {
    expr = (host {}).users.mutableUsers;
    expected = true;
  };

  testNoPasswordFails = {
    expr = map (lib.hasInfix "alice") (failures (host (alice {})));
    expected = [true];
  };

  testPasswordPasses = {
    expr = failures (host {imports = [(alice {}) withPassword];});
    expected = [];
  };

  testEveryPasswordOptionCounts = {
    expr = map (opt: failures (host {imports = [(alice {}) {users.users.alice.${opt} = "x";}];})) [
      "hashedPassword"
      "hashedPasswordFile"
      "initialHashedPassword"
      "initialPassword"
      "password"
    ];
    expected = [[] [] [] [] []];
  };

  testEmptyPasswordFails = {
    expr = lib.length (failures (host {imports = [(alice {}) {users.users.alice.hashedPassword = "";}];}));
    expected = 1;
  };

  testDisabledUserNeedsNoPassword = {
    expr = failures (host {omninix.hostUsers.alice.enable = false;});
    expected = [];
  };

  testBootstrapBuildsButWarns = let
    c = host {
      imports = [(alice {})];
      omninix.allowInsecureBootstrap = true;
    };
  in {
    expr = {
      failures = failures c;
      noPasswordLogin = c.users.allowNoPasswordLogin;
      warned = lib.any (lib.hasInfix "allowInsecureBootstrap") c.warnings;
    };
    expected = {
      failures = [];
      noPasswordLogin = true;
      warned = true;
    };
  };

  testBootstrapClosesOnceEveryoneHasAPassword = {
    expr =
      (host {
        imports = [(alice {}) withPassword];
        omninix.allowInsecureBootstrap = true;
      }).users.allowNoPasswordLogin;
    expected = false;
  };
}
