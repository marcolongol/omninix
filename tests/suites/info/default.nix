{
  lib,
  inputs,
  evalHosts,
  ...
}: let
  toggle = kind: name: {lib, ...}: {
    options.${kind}.${name}.enable = lib.mkEnableOption name;
  };

  host = extra:
    (evalHosts {
      roles = {
        web = toggle "roles" "web";
        idle = toggle "roles" "idle";
      };
      profiles = {
        git = toggle "profiles" "git";
        games = toggle "profiles" "games";
      };
      users.alice.profiles.git.enable = true;
      hosts.test = {
        imports = [extra];
        roles.web.enable = true;
        omninix.hostUsers.alice = {
          enable = true;
          extraGroups = ["wheel"];
        };
        users.users.alice.hashedPassword = "$y$fake";
      };
    })
    .test;

  hasInfo = config: lib.any (p: (p.name or "") == "omninix-info") config.environment.systemPackages;

  data = (host {}).omninix.info.data;

  usesGum = config: let
    command = lib.findFirst (p: (p.name or "") == "omninix-info") null config.environment.systemPackages;
  in
    lib.hasInfix "/bin/gum" command.drvAttrs.text || lib.hasInfix "-gum-" command.drvAttrs.text;
in {
  testInstalledByDefault = {
    expr = hasInfo (host {});
    expected = true;
  };

  testOptOut = {
    expr = let
      config = host {omninix.info.enable = false;};
    in {
      installed = hasInfo config;
      file = config.environment.etc ? "omninix/info.json";
      revision = config.system.configurationRevision;
    };
    expected = {
      installed = false;
      file = false;
      revision = null;
    };
  };

  testOverlaysOverrideIt = {
    expr = let
      config = host {
        nixpkgs.overlays = [(_: prev: {omninix-info = prev.omninix-info.overrideAttrs {name = "my-info";};})];
      };
    in
      lib.any (p: (p.name or "") == "my-info") config.environment.systemPackages;
    expected = true;
  };

  testFancyByDefault = {
    expr = {
      fancy = usesGum (host {});
      plain = usesGum (host {omninix.info.fancy = false;});
    };
    expected = {
      fancy = true;
      plain = false;
    };
  };

  testHostData = {
    expr = {
      inherit (data) host system roles users;
    };
    expected = {
      host = "test";
      system = "x86_64-linux";
      roles = ["web"];
      users.alice = {
        groups = ["wheel"];
        profiles = ["git"];
      };
    };
  };

  testHostFile = {
    expr = builtins.fromJSON (host {}).environment.etc."omninix/info.json".text == data;
    expected = true;
  };

  testRevisions = {
    expr = {
      config = data.config.revision == (inputs.self.shortRev or inputs.self.dirtyShortRev or null);
      configurationRevision = (host {}).system.configurationRevision == (inputs.self.rev or inputs.self.dirtyRev or null);
      nixpkgs = data.inputs.nixpkgs.revision == inputs.nixpkgs.shortRev;
    };
    expected = {
      config = true;
      configurationRevision = true;
      nixpkgs = true;
    };
  };
}
