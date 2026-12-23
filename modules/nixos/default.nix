{
  config,
  lib,
  ...
}: let
  cfg = config.omninix;
  inherit (cfg) activeUsers;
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
  };

  config = lib.mkIf (activeUsers != []) {
    users.users = lib.genAttrs activeUsers (name: {
      isNormalUser = true;
      extraGroups = cfg.defaultUserGroups ++ cfg.hostUsers.${name}.extraGroups;
    });
  };
}
