{fleet}: {
  config,
  lib,
  hostName,
  ...
}: let
  hostFile = fleet.secretFile hostName;
  usersWithSecret = lib.filter (name: fleet.secretFile "users/${name}" != null) config.omninix.activeUsers;
in {
  imports = [(lib.modules.importApply ../shared/secrets.nix {inherit fleet;})];

  config = lib.mkMerge [
    (lib.mkIf (hostFile != null) {
      sops.defaultSopsFile = lib.mkDefault hostFile;
    })

    {
      sops.secrets = lib.listToAttrs (map (name:
        lib.nameValuePair "user-password-${name}" {
          sopsFile = fleet.secretFile "users/${name}";
          key = "hashed-password";
          neededForUsers = true;
        })
      usersWithSecret);

      users.users = lib.genAttrs usersWithSecret (name: {
        hashedPasswordFile = config.sops.secrets."user-password-${name}".path;
      });
    }
  ];
}
