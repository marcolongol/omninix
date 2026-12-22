{
  config,
  lib,
  ...
}: let
  cfg = config.omninix;
  inherit (cfg) activeUsers;

  hasPassword = name: let
    u = config.users.users.${name};
    # An empty string doesn't count: it logs in without a password.
    set = v: v != null && v != "";
  in
    lib.any set [u.hashedPasswordFile u.hashedPassword u.initialHashedPassword u.initialPassword u.password];

  usersWithoutPassword = lib.filter (name: !(hasPassword name)) activeUsers;
  bootstrapping = cfg.allowInsecureBootstrap && usersWithoutPassword != [];
in {
  imports = [
    ../shared/host-users.nix
    ./persistence.nix
  ];

  options.omninix = {
    # Declared again: it merges with the shared declaration (host-users.nix).
    hostUsers = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options.extraGroups = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Groups for this user on top of omninix.defaultUserGroups. Grant privileged groups (wheel, docker) here, per user.";
        };
      });
    };

    defaultUserGroups = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Groups every active user joins. Empty by default: no one gets wheel or docker without asking.";
    };

    allowInsecureBootstrap = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Build even if an active user has no password, allowing passwordless login. For a first install only.";
    };
  };

  config = lib.mkIf (activeUsers != []) {
    users = {
      users = lib.genAttrs activeUsers (name: {
        isNormalUser = true;
        extraGroups = cfg.defaultUserGroups ++ cfg.hostUsers.${name}.extraGroups;
      });

      mutableUsers = lib.mkDefault false;

      allowNoPasswordLogin = lib.mkDefault bootstrapping;
    };

    assertions = [
      {
        assertion = cfg.allowInsecureBootstrap || usersWithoutPassword == [];
        message = ''
          OmniNix: no password for active user(s): ${toString usersWithoutPassword}

          Set one with an encrypted `hashed-password` in <secretsPath>/users/<name>.yaml,
          or with users.users.<name>.hashedPasswordFile (or hashedPassword).
          For a first install only, omninix.allowInsecureBootstrap = true builds
          with passwordless login instead.
        '';
      }
    ];

    warnings = lib.optional bootstrapping ''
      OmniNix: omninix.allowInsecureBootstrap is on and ${toString usersWithoutPassword} can log in
      without a password. Set a password and turn it off before deploying.
    '';
  };
}
