{lib}: let
  defaults = {
    hosts = {};
    users = {};
    roles = {};
    profiles = {};
    nixosModules = {};
    darwinModules = {};
    homeModules = {};
    packages = {};
    overlays = {};

    extraRoles = {};
    extraProfiles = {};
    extraNixosModules = {};
    extraDarwinModules = {};
    extraHomeModules = {};
    extraOverlays = {};

    secretsPath = null;
    allowUnfree = false;
    defaultSystem = "x86_64-linux";
    hostSystems = {};
    userSystems = {};
    hostInputs = {};
    userInputs = {};
  };

  # sops encrypts values, not key names: no decryption needed.
  sopsKeys = file:
    lib.filter (key: key != "sops") (lib.concatMap (line: let
      key = builtins.match "([A-Za-z0-9_.-]+):.*" line;
    in
      lib.optionals (key != null) key) (lib.splitString "\n" (builtins.readFile file)));

  mkFleet = settings: let
    s = defaults // settings;
    inherit (s) inputs;
    o = lib.omninix;

    systemOf = name: s.hostSystems.${name} or s.defaultSystem;
    userSystemOf = name: s.userSystems.${name} or s.defaultSystem;
    isDarwin = name: lib.hasSuffix "-darwin" (systemOf name);

    borrowAll = kind: lib.mapAttrs (o.borrow kind);
    ownRoleHalves = o.splitRoles s.roles;
    extraRoleHalves = o.splitRoles (o.newExtras "roles" s.roles s.extraRoles);
    profiles = o.withExtras "profiles" s.profiles (borrowAll "profiles" s.extraProfiles);
    homeModules = o.withExtras "homeModules" s.homeModules s.extraHomeModules;
    sharedHomeModules = lib.attrValues profiles ++ lib.attrValues homeModules;

    secretFile = name: let
      file = s.secretsPath + "/${name}.yaml";
    in
      if s.secretsPath != null && builtins.pathExists file
      then file
      else null;

    darwinHosts = lib.filterAttrs (name: _: isDarwin name) s.hosts;

    sharedSecretsFile = secretFile "shared";

    errors =
      lib.optional (unknownSettings != []) "unknown settings: ${toString unknownSettings}"
      ++ lib.mapAttrsToList (option: names: "${option} names unknown host(s): ${toString names}")
      (o.unknownNamesIn s.hosts {inherit (s) hostSystems hostInputs;})
      ++ lib.mapAttrsToList (option: names: "${option} names unknown user(s): ${toString names}")
      (o.unknownNamesIn s.users {inherit (s) userSystems userInputs;})
      ++ lib.optional (s.secretsPath != null && !(inputs ? sops-nix))
      "secretsPath needs a sops-nix flake input"
      ++ lib.optional ((s.users != {} || (sharedHomeModules != [] && s.hosts != {})) && !(inputs ? home-manager))
      "Home Manager modules need a home-manager flake input (user files: ${toString (lib.attrNames s.users)}; shared home modules: ${toString (lib.length sharedHomeModules)})"
      ++ lib.optional (darwinHosts != {} && !(inputs ? nix-darwin)) ''
        darwin hosts (${toString (lib.attrNames darwinHosts)}) need a nix-darwin flake input:

          inputs.nix-darwin = {
            url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
            inputs.nixpkgs.follows = "nixpkgs";
          };'';
    unknownSettings = lib.attrNames (removeAttrs settings (["inputs"] ++ lib.attrNames defaults));
  in {
    inherit inputs errors secretFile systemOf userSystemOf darwinHosts sharedSecretsFile;

    sharedSecrets = lib.optionals (sharedSecretsFile != null) (sopsKeys sharedSecretsFile);
    inherit (s) users packages secretsPath allowUnfree;

    nixosHosts = lib.filterAttrs (name: _: !(isDarwin name)) s.hosts;

    inputsFor = name: inputs // (s.hostInputs.${name} or {});
    userInputsFor = name: inputs // (s.userInputs.${name} or {});

    hostModules = {
      nixos =
        lib.attrValues (ownRoleHalves.nixos // borrowAll "roles" extraRoleHalves.nixos)
        ++ lib.attrValues (o.withExtras "nixosModules" s.nixosModules s.extraNixosModules);
      darwin =
        lib.attrValues (ownRoleHalves.darwin // borrowAll "roles" extraRoleHalves.darwin)
        ++ lib.attrValues (o.withExtras "darwinModules" s.darwinModules s.extraDarwinModules);
    };

    homeModulesFor = name: let
      secret = secretFile "users/${name}";
    in
      sharedHomeModules
      ++ lib.optional (s.users ? ${name}) s.users.${name}
      ++ [
        {
          # No default: it would move with each release and silently change every
          # home relying on it.
          home.stateVersion = lib.mkDefault (throw ''
            OmniNix: ${name}'s home has no home.stateVersion. Set it in
            ${name}'s config to the Home Manager release this home started
            on (for a new user, the current one), and keep it there:
              home.stateVersion = "26.11";'');
        }
        ../modules/shared/requirements.nix
        ../modules/home/persistence.nix
        # `inputs` is a special argument here, so imports may depend on it.
        ({inputs, ...}: {imports = lib.optional (inputs ? sops-nix) inputs.sops-nix.homeManagerModules.sops;})
      ]
      ++ lib.optional (secret != null) {sops.defaultSopsFile = lib.mkDefault secret;};

    overlays = o.allOverlays {
      inherit inputs;
      inherit (s) packages overlays;
      extras = o.newExtras "overlays" s.overlays s.extraOverlays;
    };
  };

  check = fleet: value:
    if fleet.errors == []
    then value
    else throw "OmniNix: ${lib.concatStringsSep "\nOmniNix: " fleet.errors}";
in {
  inherit mkFleet check sopsKeys;
  fleetDefaults = defaults;
}
