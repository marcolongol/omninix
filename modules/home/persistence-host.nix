{
  config,
  lib,
  options,
  osConfig,
  ...
}: let
  cfg = config.omninix.persistence;
  asSet = key: entry:
    if lib.isString entry
    then {${key} = entry;}
    else entry;
in {
  # optionalAttrs, not mkIf: setting an option that doesn't exist is an
  # error even inside a false mkIf.
  config = lib.optionalAttrs (options.home ? persistence) (lib.mkIf (osConfig.environment.persistence."/persist".enable or false) {
    home.persistence."/persist" = {
      # impermanence creates missing folders as 0755; a home's should be private.
      directories = map (d: {mode = "0700";} // asSet "directory" d) cfg.directories;
      files = map (f: lib.recursiveUpdate {parentDirectory.mode = "0700";} (asSet "file" f)) cfg.files;
    };
  });
}
