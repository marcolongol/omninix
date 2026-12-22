{
  lib,
  inputs,
  evalFlake,
  ...
}: let
  system = "x86_64-linux";
  fixture = ./fixture;

  fixtureFlake = extra:
    evalFlake {
      imports = [extra];
      omninix = {
        hostsDir = fixture + "/hosts";
        usersDir = fixture + "/users";
        packagesDir = fixture + "/packages";
        overlaysDir = fixture + "/overlays";
      };
    };

  flake = fixtureFlake {};

  withProbe = extra:
    fixtureFlake {
      imports = [extra];
      perSystem = {pkgs, ...}: {legacyPackages.pkgs = pkgs;};
    };

  pkgsOf = f: {
    host = f.nixosConfigurations.laptop.pkgs;
    home = f.homeConfigurations.alice.pkgs;
    perSystem = f.legacyPackages.${system}.pkgs;
  };
in {
  testEveryPackageSetHasThem = {
    expr = lib.mapAttrs (_: pkgs: {
      hello = pkgs ? hello-fixture;
      order = pkgs.omninixOrder;
    }) (pkgsOf (withProbe {}));
    expected = let
      same = {
        hello = true;
        order = ["a" "b"];
      };
    in {
      host = same;
      home = same;
      perSystem = same;
    };
  };

  testExtraOverlays = {
    expr = lib.mapAttrs (_: pkgs: pkgs.omninixOrder) (pkgsOf (withProbe {
      omninix.extraOverlays = {
        y-path = fixture + "/extra-overlay.nix";
        z-extra = _: prev: {omninixOrder = (prev.omninixOrder or []) ++ ["extra"];};
        b-second = _: prev: {omninixOrder = (prev.omninixOrder or []) ++ ["clash"];};
      };
    }));
    expected = {
      host = ["path" "extra" "a" "b"];
      home = ["path" "extra" "a" "b"];
      perSystem = ["path" "extra" "a" "b"];
    };
  };

  testOverlaysOverridePackages = {
    expr = flake.nixosConfigurations.laptop.pkgs.hello-fixture.overridden or false;
    expected = true;
  };

  testPackageGetsInputs = {
    expr = flake.nixosConfigurations.laptop.pkgs.inputs-fixture.text;
    expected = "1";
  };

  testPackagesOutput = {
    expr = lib.attrNames flake.packages.${system};
    expected = ["hello-fixture" "inputs-fixture" "private-fixture"];
  };

  testInternalPackageStaysHere = {
    expr = {
      here = flake.nixosConfigurations.laptop.pkgs.private-fixture.text;
      exported = (inputs.nixpkgs.legacyPackages.${system}.extend flake.overlays.packages) ? private-fixture;
    };
    expected = {
      here = "1";
      exported = false;
    };
  };

  testExportedOverlays = {
    expr = {
      names = lib.attrNames flake.overlays;
      first = (inputs.nixpkgs.legacyPackages.${system}.extend flake.overlays.a-first).omninixOrder;
    };
    expected = {
      names = ["a-first" "packages"];
      first = ["a"];
    };
  };

  testOverlayNamedPackages = {
    expr = let
      f = evalFlake {
        omninix = {
          hostsDir = fixture + "/hosts";
          overlaysDir = fixture + "/overlays-clash";
        };
      };
    in
      (builtins.tryEval f.nixosConfigurations.laptop.pkgs.hello).success;
    expected = false;
  };

  testExportedOverlay = {
    expr = let
      pkgs = inputs.nixpkgs.legacyPackages.${system}.extend flake.overlays.packages;
    in {
      shared = pkgs ? hello-fixture && !(pkgs ? omninixOrder);
      replaces = (builtins.tryEval (pkgs.extend flake.overlays.packages).hello-fixture.name).success;
      inputs = pkgs.inputs-fixture.text;
    };
    expected = {
      shared = true;
      replaces = false;
      inputs = "1";
    };
  };

  testAllowUnfree = {
    expr = lib.mapAttrs (_: pkgs: pkgs.config.allowUnfree) (pkgsOf (withProbe {omninix.allowUnfree = true;}));
    expected = {
      host = true;
      home = true;
      perSystem = true;
    };
  };

  testHostCanAllowUnfreeAlone = {
    expr =
      (lib.omninix.mkNixosConfigurations {
        inherit inputs;
        hosts.h = {
          system.stateVersion = "26.11";
          nixpkgs.config.allowUnfree = true;
        };
      }).h.pkgs.config.allowUnfree;
    expected = true;
  };

  testNothingConfigured = {
    expr = let
      f = evalFlake {};
    in {
      packages = f.packages.${system};
      overlays = f ? overlays && f.overlays != {};
    };
    expected = {
      packages = {};
      overlays = false;
    };
  };
}
