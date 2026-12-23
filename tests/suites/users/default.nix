{
  lib,
  evalHosts,
  failures,
  ...
}: let
  host = module: (evalHosts {hosts.test = module;}).test;

  alice = extra: {omninix.hostUsers.alice = {enable = true;} // extra;};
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

  testMutableUsersUntouched = {
    expr = (host (alice {})).users.mutableUsers;
    expected = true;
  };

  testPasswordIsUpToTheUser = {
    expr = failures (host (alice {}));
    expected = [];
  };
}
