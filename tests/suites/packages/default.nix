# packagesDir, overlaysDir and allowUnfree: one package set for hosts, homes
# and the flake's own packages.
{
  lib,
  inputs,
  evalFlake,
  ...
}: let
  system = "x86_64-linux";
  fixture = ./fixture;

  # The fixture flake, plus `extra` (more modules or settings).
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

  # A flake whose perSystem exposes its pkgs, so tests can read it.
  withProbe = extra:
    fixtureFlake {
      imports = [extra];
      perSystem = {pkgs, ...}: {legacyPackages.pkgs = pkgs;};
    };

  # The three package sets that should agree.
  pkgsOf = f: {
    host = f.nixosConfigurations.laptop.pkgs;
    home = f.homeConfigurations.alice.pkgs;
    perSystem = f.legacyPackages.${system}.pkgs;
  };
in {
  # Packages and overlays reach hosts, standalone homes and perSystem alike.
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

  # extraOverlays, functions or files, run before ours whatever their names,
  # everywhere; on a name clash, ours win.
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

  # Overlays come after the packages, so they can override them.
  testOverlaysOverridePackages = {
    expr = flake.nixosConfigurations.laptop.pkgs.hello-fixture.overridden or false;
    expected = true;
  };

  # A package asking for `inputs` gets the flake's.
  testPackageGetsInputs = {
    expr = flake.nixosConfigurations.laptop.pkgs.inputs-fixture.text;
    expected = "1";
  };

  # packages.<system>: every package that builds there, internal/ ones too
  # (your own `nix build` and `nix run`).
  testPackagesOutput = {
    expr = lib.attrNames flake.packages.${system};
    expected = ["hello-fixture" "inputs-fixture" "private-fixture"];
  };

  # packagesDir's internal/ packages are used here like the others, and
  # never part of overlays.packages.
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

  # overlaysDir's own overlays are exported by name, internal/ ones aren't;
  # both apply here (testEveryPackageSetHasThem).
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

  # `packages` is the packages overlay's name: an overlay file with that name
  # fails your own hosts, before any other flake uses your exports.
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

  # overlays.packages: for other flakes. Adds packages and nothing else, and
  # never replaces one they have (here, ours from a first application). A
  # package asking for `inputs` gets ours: the flake it was written in.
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

  # Off by default, without overriding a host that turns it on itself.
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

  # Nothing set: no packages and no overlays outputs.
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
