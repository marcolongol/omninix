{
  lib,
  evalHosts,
  ...
}: let
  inherit (lib.omninix) unknownNames;
in {
  testHostNameDefaultsToName = {
    expr = (evalHosts {hosts.laptop = {};}).laptop.networking.hostName;
    expected = "laptop";
  };

  testHostCanOverrideHostName = {
    expr = (evalHosts {hosts.laptop = {networking.hostName = "work-laptop";};}).laptop.networking.hostName;
    expected = "work-laptop";
  };

  testPlatforms = {
    expr = lib.mapAttrs (_: c: c.nixpkgs.hostPlatform.system) (evalHosts {
      hosts = {
        laptop = {};
        pi = {};
      };
      hostSystems.pi = "aarch64-linux";
    });
    expected = {
      laptop = "x86_64-linux";
      pi = "aarch64-linux";
    };
  };

  testPlatformMismatchThrows = {
    expr =
      (builtins.tryEval
        (evalHosts {hosts.pi = {nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";};}).pi.nixpkgs.hostPlatform.system).success;
    expected = false;
  };

  testModuleArguments = {
    expr =
      (evalHosts {
        hosts.laptop = {
          hostName,
          inputs,
          ...
        }: {
          environment.etc.probe.text = "${hostName} ${toString (inputs ? nixpkgs)}";
        };
      }).laptop.environment.etc.probe.text;
    expected = "laptop 1";
  };

  testUnknownNames = {
    expr = unknownNames {laptop = {};} {
      laptop = "x86_64-linux";
      lpatop = "aarch64-linux";
    };
    expected = ["lpatop"];
  };

  testUnknownHostSystemThrows = {
    expr =
      (builtins.tryEval (evalHosts {
        hosts.laptop = {};
        hostSystems.lpatop = "aarch64-linux";
      })).success;
    expected = false;
  };
}
