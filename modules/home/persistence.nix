{lib, ...}: let
  # Relayed to impermanence, which checks the settings.
  entries = lib.types.listOf (lib.types.either lib.types.str (lib.types.attrsOf lib.types.anything));
in {
  options.omninix.persistence = {
    directories = lib.mkOption {
      type = entries;
      default = [];
      example = lib.literalExpression ''[".ssh" { directory = "Public"; mode = "0755"; }]'';
      description = ''
        Folders in the home to keep under /persist/home/<user>, when the host persists.
        Each is a path or a set of impermanence's directory settings. New folders get mode 0700.
      '';
    };
    files = lib.mkOption {
      type = entries;
      default = [];
      example = lib.literalExpression ''[".zsh_history" { file = ".config/app.json"; method = "symlink"; }]'';
      description = ''
        Files in the home to keep under /persist/home/<user>, when the host persists.
        Each is a path or a set of impermanence's file settings. New parent folders get mode 0700.
      '';
    };
  };
}
