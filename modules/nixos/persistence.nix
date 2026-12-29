{lib, ...}: let
  # Relayed to impermanence, which checks the settings.
  entries = lib.types.listOf (lib.types.either lib.types.str (lib.types.attrsOf lib.types.anything));
in {
  options.omninix.persistence = {
    directories = lib.mkOption {
      type = entries;
      default = [];
      example = lib.literalExpression ''["/var/lib/docker" { directory = "/var/lib/app"; user = "app"; group = "app"; mode = "0700"; }]'';
      description = ''
        System directories to keep under /persist. Applied by roles.impermanent when it's enabled.
        Each is a path or a set of impermanence's directory settings.
      '';
    };
    files = lib.mkOption {
      type = entries;
      default = [];
      example = lib.literalExpression ''["/etc/adjtime" { file = "/etc/app.key"; parentDirectory.mode = "0700"; }]'';
      description = ''
        System files to keep under /persist. Applied by roles.impermanent when it's enabled.
        Each is a path or a set of impermanence's file settings.
      '';
    };
  };
}
