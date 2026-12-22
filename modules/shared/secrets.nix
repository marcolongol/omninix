{fleet}: {lib, ...}: {
  options.omninix.secrets.shared = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    readOnly = true;
    default = fleet.sharedSecretsFile;
    defaultText = lib.literalExpression ''"<secretsPath>/shared.yaml", or null without one'';
    description = "`<secretsPath>/shared.yaml`, whose top-level keys OmniNix declares as secrets on every host; null when there's no such file.";
  };

  config.sops.secrets = lib.genAttrs fleet.sharedSecrets (_: {sopsFile = fleet.sharedSecretsFile;});
}
