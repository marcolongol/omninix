{
  lib,
  inputs,
  evalHosts,
  ...
}: let
  host = {
    enabled,
    users ? {},
    withHomeManager ? true,
    homeStateVersion ? true,
  }:
    (evalHosts {
      inherit users homeStateVersion;
      inputs =
        if withHomeManager
        then inputs
        else removeAttrs inputs ["home-manager"];
      hosts.test = {
        omninix.hostUsers = lib.genAttrs enabled (_: {enable = true;});
        users.users = lib.genAttrs enabled (_: {hashedPassword = "$y$fake";});
      };
    })
    .test;

  homes = args: (host args).home-manager.users;

  aliceFile = {home.file.greeting.text = "hi";};
in {
  testUserFileApplied = {
    expr =
      (homes {
        enabled = ["alice"];
        users.alice = aliceFile;
      }).alice.home.file.greeting.text;
    expected = "hi";
  };

  testInactiveUserHasNoHome = {
    expr =
      homes {
        enabled = [];
        users.alice = aliceFile;
      } ? alice;
    expected = false;
  };

  testActiveUserWithoutFileGetsHome = {
    expr = lib.attrNames (homes {enabled = ["bob"];});
    expected = ["bob"];
  };

  testStateVersionRequired = {
    expr =
      (builtins.tryEval
        (homes {
          enabled = ["bob"];
          homeStateVersion = false;
        }).bob.home.stateVersion).success;
    expected = false;
  };

  testUserCanSetStateVersion = {
    expr =
      (homes {
        enabled = ["alice"];
        users.alice = {home.stateVersion = "25.11";};
      }).alice.home.stateVersion;
    expected = "25.11";
  };

  testSharedPkgs = {
    expr = {inherit ((host {enabled = ["bob"];}).home-manager) useGlobalPkgs useUserPackages;};
    expected = {
      useGlobalPkgs = true;
      useUserPackages = true;
    };
  };

  testUserFileGetsInputs = {
    expr =
      (homes {
        enabled = ["alice"];
        users.alice = {inputs, ...}: {home.file.probe.text = toString (inputs ? nixpkgs);};
      }).alice.home.file.probe.text;
    expected = "1";
  };

  testUsersWithoutHomeManagerThrows = {
    expr =
      (builtins.tryEval (host {
        enabled = ["alice"];
        users.alice = aliceFile;
        withHomeManager = false;
      })).success;
    expected = false;
  };

  testNoUsersNoHomeManagerIsFine = {
    expr =
      (host {
        enabled = ["bob"];
        withHomeManager = false;
      }).omninix.activeUsers;
    expected = ["bob"];
  };
}
