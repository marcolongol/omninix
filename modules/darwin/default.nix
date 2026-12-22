{
  config,
  lib,
  ...
}: let
  inherit (config.omninix) activeUsers;
in {
  imports = [../shared/host-users.nix];

  config = lib.mkIf (activeUsers != []) {
    users.users = lib.genAttrs activeUsers (name: {home = lib.mkDefault "/Users/${name}";});

    system.primaryUser = lib.mkIf (lib.length activeUsers == 1) (lib.mkDefault (lib.head activeUsers));
  };
}
