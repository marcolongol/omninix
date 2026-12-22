{
  config,
  lib,
  options,
  osConfig,
  ...
}: {
  # optionalAttrs, not mkIf: setting an option that doesn't exist is an
  # error even inside a false mkIf.
  config = lib.optionalAttrs (options.home ? persistence) (lib.mkIf (osConfig.environment.persistence."/persist".enable or false) {
    home.persistence."/persist" = {
      inherit (config.omninix.persistence) directories files;
    };
  });
}
