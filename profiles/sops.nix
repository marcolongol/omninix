# The home side of roles/sops, for standalone homes too.
{
  config,
  lib,
  options,
  ...
}: let
  cfg = config.profiles.sops;
  userFile = cfg.dir + "/users/${config.home.username}.yaml";
in {
  options.profiles.sops = {
    enable = lib.mkEnableOption "a default sops file picked up by name: `<dir>/users/<user>.yaml`";
    dir = lib.mkOption {
      type = lib.types.path;
      example = lib.literalExpression "./secrets";
      description = "Directory of sops files, the same one as `roles.sops.dir`. The file is used only if it exists.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      omninix.requirements = [
        {
          by = "profiles.sops";
          option = "sops.secrets";
          module = "sops-nix's Home Manager module (inputs.sops-nix.homeManagerModules.sops)";
        }
      ];
    }
    (lib.optionalAttrs (options ? sops) {
      sops.defaultSopsFile = lib.mkIf (builtins.pathExists userFile) (lib.mkDefault userFile);
    })
  ]);
}
