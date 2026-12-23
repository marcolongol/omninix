# sops files picked up by name. Never imports sops-nix itself: that's the
# fleet's input.
{
  config,
  lib,
  options,
  ...
}: let
  cfg = config.roles.sops;

  hostFile = cfg.dir + "/${config.networking.hostName}.yaml";
  sharedFile = cfg.dir + "/shared.yaml";

  # sops encrypts values, not key names: no decryption needed.
  # shortcut: reads unquoted top-level keys only, use a YAML parser if that's not enough.
  topLevelKeys = file:
    lib.filter (key: key != "sops") (lib.concatMap (line: let
      key = builtins.match "([A-Za-z0-9_.-]+):.*" line;
    in
      lib.optionals (key != null) key) (lib.splitString "\n" (builtins.readFile file)));
in {
  options.roles.sops = {
    enable = lib.mkEnableOption "sops files picked up by name from `dir`: `<host>.yaml` is the host's default sops file, and each top-level key of `shared.yaml` a secret on the host";
    dir = lib.mkOption {
      type = lib.types.path;
      example = lib.literalExpression "./secrets";
      description = "Directory of sops files. Each file is used only if it exists.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      omninix.requirements = [
        {
          by = "roles.sops";
          option = "sops.secrets";
          module = "sops-nix's module (inputs.sops-nix.nixosModules.sops, or darwinModules.sops on a Mac)";
        }
      ];
    }
    (lib.optionalAttrs (options ? sops) {
      sops = {
        defaultSopsFile = lib.mkIf (builtins.pathExists hostFile) (lib.mkDefault hostFile);
        secrets = lib.optionalAttrs (builtins.pathExists sharedFile) (lib.genAttrs (topLevelKeys sharedFile) (_: {sopsFile = sharedFile;}));
      };
    })
  ]);
}
