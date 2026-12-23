{omninixLib}: {
  config,
  lib,
  inputs,
  ...
}: let
  cfg = config.omninix;
  defaults = omninixLib.fleetDefaults;

  plain = lib.mapAttrs (_: omninixLib.discoverNixFiles ["default.nix"]) {
    hosts = cfg.hostsDir;
    users = cfg.usersDir;
  };

  shareable =
    lib.mapAttrs (_: omninixLib.discoverPieces ["default.nix"]) {
      profiles = cfg.profilesDir;
      nixosModules = cfg.nixosModulesDir;
      darwinModules = cfg.darwinModulesDir;
      homeModules = cfg.homeModulesDir;
      packages = cfg.packagesDir;
      overlays = cfg.overlaysDir;
    }
    // {roles = omninixLib.discoverPieces ["default.nix" "darwin.nix"] cfg.rolesDir;};

  settings =
    {inherit inputs;}
    // plain
    // lib.mapAttrs (_: pieces: pieces.all) shareable
    // {
      inherit
        (cfg)
        extraRoles
        extraProfiles
        extraNixosModules
        extraDarwinModules
        extraHomeModules
        extraOverlays
        secretsPath
        allowUnfree
        defaultSystem
        hostSystems
        userSystems
        hostInputs
        userInputs
        ;
      overlays =
        if shareable.overlays.exportable ? packages
        then throw "OmniNix: overlaysDir has an overlay named `packages`, which is taken by the packages overlay: rename it, or move it to internal/"
        else shareable.overlays.all;
    };
  fleet = omninixLib.mkFleet settings;

  dirOption = description:
    lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      inherit description;
    };

  systemsOption = what:
    lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      example = {pi = "aarch64-linux";};
      description = "Per-${what} system, overriding defaultSystem. Unknown names are an error.";
    };

  inputsOption = what:
    lib.mkOption {
      # lazyAttrsOf raw: inputs pass through untouched, read only when used.
      type = lib.types.attrsOf (lib.types.lazyAttrsOf lib.types.raw);
      default = {};
      example = lib.literalExpression "{ pi.nixpkgs = inputs.nixpkgs-unstable; }";
      description = "Per-${what} flake inputs, merged over your flake's own for that ${what} only (its nixpkgs, Home Manager and `inputs` argument). Unknown names are an error.";
    };

  extraOption = what: example:
    lib.mkOption {
      type = lib.types.attrsOf (lib.types.addCheck lib.types.raw (v: builtins.isPath v || builtins.isString v || builtins.isFunction v || builtins.isAttrs v));
      default = {};
      example = lib.literalExpression example;
      description = "More ${what} by name, e.g. from another flake. Yours win a name clash. Your flake uses them but never exports them.";
    };
in {
  options.omninix = {
    hostsDir = dirOption "Hosts: each `<name>.nix` or `<name>/default.nix` becomes nixosConfigurations.<name>, or darwinConfigurations.<name> when its system (hostSystems) is darwin.";
    usersDir = dirOption "Users (Home Manager modules): the home of `<name>` on every host enabling them, and homeConfigurations.<name>.";
    rolesDir = dirOption "Roles: modules every host imports, each off until a host sets roles.<name>.enable. A file, or a directory's default.nix, is for NixOS hosts; a directory's darwin.nix is for Macs. Exported as `roles`.";
    profilesDir = dirOption "Profiles: Home Manager modules every home imports, each off until a user sets profiles.<name>.enable. Exported as `profiles`.";
    nixosModulesDir = dirOption "Always-on NixOS modules every host imports. Exported as `nixosModules`.";
    darwinModulesDir = dirOption "Always-on nix-darwin modules every Mac imports. Exported as `darwinModules`.";
    homeModulesDir = dirOption "Always-on Home Manager modules every home imports. Exported as `homeModules`.";
    packagesDir = dirOption "Packages, one `callPackage` file each (a package asking for `inputs` gets your flake's): pkgs.<name> on every host and home, packages.<system>.<name>, and the shareable overlays.packages, which leaves out those under `internal/`.";
    overlaysDir = dirOption "Overlays, one per file, applied in name order after the packages (so they can override them) on every host and home and in perSystem pkgs. Exported as `overlays.<name>`; the name `packages` is taken by the packages overlay.";
    secretsPath = dirOption "sops-nix secrets: `users/<user>.yaml` (key `hashed-password`) is that user's password and their default sops file in Home Manager; `<host>.yaml` is the host's default sops file. Needs a sops-nix input.";

    allowUnfree = lib.mkOption {
      type = lib.types.bool;
      default = defaults.allowUnfree;
      description = "Allow unfree packages on every host and home and in perSystem pkgs. A single host can set nixpkgs.config.allowUnfree itself instead.";
    };
    defaultSystem = lib.mkOption {
      type = lib.types.str;
      default = defaults.defaultSystem;
      description = "System for hosts and users not listed in hostSystems / userSystems.";
    };
    hostSystems = systemsOption "host";
    userSystems = systemsOption "user";
    hostInputs = inputsOption "host";
    userInputs = inputsOption "user";

    extraRoles =
      extraOption "roles (a role given as a module, not a path, has no darwin half and reaches NixOS hosts only)"
      "{ inherit (their-config.roles) desktop; }";
    extraProfiles = extraOption "profiles" "{ inherit (their-config.profiles) developer; }";
    extraNixosModules = extraOption "always-on NixOS modules" "{ disko = inputs.disko.nixosModules.disko; }";
    extraDarwinModules = extraOption "always-on nix-darwin modules" "{ inherit (their-config.darwinModules) dock; }";
    extraHomeModules = extraOption "always-on Home Manager modules" "{ inherit (their-config.homeModules) tmux; }";
    extraOverlays = extraOption "overlays" "{ comin = inputs.comin.overlays.default; }";
  };

  config.flake = lib.mkMerge [
    {
      nixosConfigurations = omninixLib.mkNixosConfigurations settings;

      # mkDefault per entry: a flake's own entry of the same name replaces ours
      # instead of merging with it.
      nixosModules = lib.mapAttrs (_: lib.mkDefault) shareable.nixosModules.exportable;
    }

    # Only when non-empty, so a flake doesn't get outputs it might define
    # itself.
    (lib.mkIf (fleet.users != {}) {homeConfigurations = omninixLib.mkHomeConfigurations settings;})
    (lib.mkIf (fleet.darwinHosts != {}) {darwinConfigurations = omninixLib.mkDarwinConfigurations settings;})
    (lib.mkIf (shareable.roles.exportable != {}) {roles = shareable.roles.exportable;})
    (lib.mkIf (shareable.profiles.exportable != {}) {profiles = shareable.profiles.exportable;})
    (lib.mkIf (shareable.darwinModules.exportable != {}) {darwinModules = shareable.darwinModules.exportable;})
    (lib.mkIf (shareable.homeModules.exportable != {}) {homeModules = shareable.homeModules.exportable;})
    (lib.mkIf (shareable.packages.exportable != {}) {overlays.packages = lib.mkDefault (omninixLib.exportOverlay inputs shareable.packages.exportable);})
    (lib.mkIf (shareable.overlays.exportable != {}) {overlays = lib.mapAttrs (_: file: lib.mkDefault (import file)) shareable.overlays.exportable;})
  ];

  config.perSystem = {system, ...}: let
    pkgs = import inputs.nixpkgs {
      inherit system;
      inherit (fleet) overlays;
      config.allowUnfree = fleet.allowUnfree;
    };
  in
    lib.mkIf (fleet.overlays != [] || fleet.allowUnfree) {
      _module.args.pkgs = lib.mkDefault pkgs;
      packages = lib.mapAttrs (_: lib.mkDefault) (omninixLib.packagesFor fleet.packages pkgs);
    };
}
