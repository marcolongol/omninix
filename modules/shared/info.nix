{
  omninixRevision,
  omninixPackages,
}: {
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.omninix.info;

  enabledNames = set: lib.attrNames (lib.filterAttrs (_: v: v.enable or false) set);

  revision = input: {
    revision = input.shortRev or input.dirtyShortRev or null;
    date = let
      d = input.lastModifiedDate or null;
    in
      if d == null
      then null
      else "${builtins.substring 0 4 d}-${builtins.substring 4 2 d}-${builtins.substring 6 2 d}";
  };

  data = {
    host = config.networking.hostName;
    inherit (pkgs.stdenv.hostPlatform) system;
    stateVersion = toString config.system.stateVersion;
    config = revision (inputs.self or {});
    omninix = omninixRevision;
    inputs = lib.mapAttrs (_: revision) (removeAttrs inputs ["self"]);
    roles = enabledNames (config.roles or {});
    users = lib.genAttrs config.omninix.activeUsers (name: {
      groups = config.users.users.${name}.extraGroups or [];
      profiles = enabledNames (config.home-manager.users.${name}.profiles or {});
    });
    secrets = lib.attrNames (config.sops.secrets or {});
  };
in {
  options.omninix.info = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install `omninix-info` (`--json` for scripts) and the `/etc/omninix/info.json` it reads, and set system.configurationRevision to the config's commit. Every commit is then a new system, even one that changes nothing for this host; turn this off to avoid that.";
    };

    fancy = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Draw omninix-info's output with gum (boxes, colours). It adds gum (about 15 MiB) to the host; off, the output is plain text with colours and no extra dependencies.";
    };

    data = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      readOnly = true;
      default = data;
      defaultText = lib.literalMD "what OmniNix knows about this host";
      description = "What omninix-info shows that's known when the host is built. Read-only.";
    };
  };

  config = lib.mkIf cfg.enable {
    # First, so the fleet's own overlays can override it.
    nixpkgs.overlays = lib.mkBefore [
      (final: prev: {inherit (omninixPackages final prev) omninix-info;})
    ];
    environment.systemPackages = [(pkgs.omninix-info.override {inherit (cfg) fancy;})];
    environment.etc."omninix/info.json".text = builtins.toJSON cfg.data;
    system.configurationRevision = lib.mkDefault (inputs.self.rev or inputs.self.dirtyRev or null);
  };
}
