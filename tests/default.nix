{
  pkgs,
  lib,
  inputs,
}: let
  # OmniNix has no home.stateVersion default, so tests give every home one:
  # above mkDefault (OmniNix's error), below a user file's own value.
  lib' =
    lib
    // {
      omninix =
        lib.omninix
        // lib.genAttrs ["mkNixosConfigurations" "mkDarwinConfigurations" "mkHomeConfigurations"] (fn: args:
          lib.omninix.${fn} (removeAttrs args ["homeStateVersion"]
            // {
              homeModules =
                (args.homeModules or {})
                // lib.optionalAttrs ((args.homeStateVersion or true) && args.inputs ? home-manager) {
                  homeStateVersion = {home.stateVersion = lib.mkOverride 999 "26.11";};
                };
            }));
    };

  evalHosts = args:
    lib.mapAttrs (_: host: host.config) (lib'.omninix.mkNixosConfigurations ({inherit inputs;}
      // args
      // {
        hosts =
          lib.mapAttrs (_: host: {
            imports = [host];
            system.stateVersion = "26.11";
          })
          args.hosts;
      }));

  evalFlake = module:
    inputs.flake-parts.lib.mkFlake {inherit inputs;} {
      imports = [inputs.self.flakeModules.default module];
      systems = ["x86_64-linux"];
    };

  failures = config:
    map (a: a.message) (lib.filter (a: !a.assertion && lib.hasPrefix "OmniNix:" a.message) config.assertions);

  mkSuite = name: tests: let
    failures = lib.runTests tests;

    report = lib.concatMapStringsSep "\n" (f: ''
      ✗ ${f.name}
          expected: ${lib.generators.toPretty {multiline = false;} f.expected}
          got:      ${lib.generators.toPretty {multiline = false;} f.result}'')
    failures;
  in
    pkgs.runCommand "omninix-tests-${name}" {
      inherit report;
      failed = toString (builtins.length failures);
    } ''
      if [ "$failed" = 0 ]; then
        touch "$out"
      else
        echo "$failed failing test(s):" >&2
        printf '%s\n' "$report" >&2
        exit 1
      fi
    '';

  suites = lib.mapAttrs (name: suite:
    mkSuite name (import suite {
      lib = lib';
      inherit inputs evalHosts evalFlake failures;
    }))
  (lib.omninix.discoverNixFiles ["default.nix"] ./suites);

  builds = lib.concatMapAttrs (_: build:
    import build {
      lib = lib';
      inherit pkgs inputs;
    })
  (lib.omninix.discoverNixFiles ["default.nix"] ./builds);
in
  suites // builds
