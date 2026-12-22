{
  lib,
  inputs,
  evalHosts,
  ...
}: let
  dockerRole = {
    config,
    lib,
    ...
  }: {
    options.roles.docker.enable = lib.mkEnableOption "docker, adding every active user to its group";
    config = lib.mkIf config.roles.docker.enable {
      virtualisation.docker.enable = true;
      users.users = lib.genAttrs config.omninix.activeUsers (_: {extraGroups = ["docker"];});
    };
  };

  gitProfile = {
    config,
    lib,
    ...
  }: {
    options.profiles.git.enable = lib.mkEnableOption "git";
    config = lib.mkIf config.profiles.git.enable {programs.git.enable = true;};
  };

  alice = {
    omninix.hostUsers.alice.enable = true;
    users.users.alice.hashedPassword = "$y$fake";
  };

  hosts = evalHosts {
    hosts = {
      with-docker = {
        imports = [alice];
        roles.docker.enable = true;
      };
      without = alice;
    };
    roles.docker = dockerRole;
    profiles.git = gitProfile;
    users.alice = {profiles.git.enable = true;};
  };
in {
  testRoleOnlyWhereEnabled = {
    expr = lib.mapAttrs (_: c: c.virtualisation.docker.enable) hosts;
    expected = {
      with-docker = true;
      without = false;
    };
  };

  testRoleReadsActiveUsers = {
    expr = lib.elem "docker" hosts.with-docker.users.users.alice.extraGroups;
    expected = true;
  };

  testProfileOnHostHome = {
    expr = hosts.without.home-manager.users.alice.programs.git.enable;
    expected = true;
  };

  testProfileOnStandaloneHome = {
    expr =
      (lib.omninix.mkHomeConfigurations {
        inherit inputs;
        users.alice = {profiles.git.enable = true;};
        profiles.git = gitProfile;
      }).alice.config.programs.git.enable;
    expected = true;
  };

  testProfileDeclaredForUserWithoutFile = {
    expr = let
      c = evalHosts {
        hosts.h = {
          omninix.hostUsers.bob.enable = true;
          users.users.bob.hashedPassword = "$y$fake";
        };
        profiles.git = gitProfile;
      };
    in
      c.h.home-manager.users.bob.profiles.git.enable;
    expected = false;
  };

  testSharedHomeModulesWithoutHomeManagerThrows = {
    expr =
      (builtins.tryEval (evalHosts {
        hosts.h = {};
        profiles.git = gitProfile;
        inputs = removeAttrs inputs ["home-manager"];
      })).success;
    expected = false;
  };
}
