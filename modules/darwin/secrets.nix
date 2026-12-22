{fleet}: {
  lib,
  hostName,
  ...
}: let
  hostFile = fleet.secretFile hostName;
in {
  imports = [(lib.modules.importApply ../shared/secrets.nix {inherit fleet;})];

  config = lib.mkIf (hostFile != null) {
    sops.defaultSopsFile = lib.mkDefault hostFile;
  };
}
