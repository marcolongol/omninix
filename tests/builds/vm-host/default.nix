{
  pkgs,
  lib,
  inputs,
}: let
  host =
    lib.omninix.nixosHostEvalArgs {
      inherit inputs;
      secretsPath = ./secrets;
      users.alice = {
        home.stateVersion = "26.11";
        home.file.greeting.text = "hi";
      };
      users.bob.home.stateVersion = "26.11";
    } "machine" {
      system.stateVersion = "26.11";
      omninix.hostUsers.alice = {
        enable = true;
        extraGroups = ["wheel"];
      };
      # The template's temporary password.
      omninix.hostUsers.bob.enable = true;
      users.users.bob.initialPassword = "omninix";
      sops.age.keyFile = "/run/test-age-key";
    };

  # sops-nix refuses keys in the (world-readable) store, so the key is
  # copied out before it decrypts.
  testKey = {
    system.activationScripts.testAgeKey = {
      deps = ["specialfs"];
      text = "install -m 0400 ${./age-key.txt} /run/test-age-key";
    };
    system.activationScripts.setupSecretsForUsers.deps = ["testAgeKey"];
  };
in
  lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    vm-host = pkgs.testers.runNixOSTest {
      name = "omninix-vm-host";
      node = {
        inherit (host) specialArgs;
        # The host sets nixpkgs options itself, so it can't take a read-only pkgs.
        pkgsReadOnly = false;
      };
      nodes.machine.imports = host.modules ++ [testKey];

      testScript = ''
        machine.wait_for_unit("multi-user.target")

        with subtest("alice exists, with only the groups she was given"):
            machine.succeed("id alice")
            machine.succeed("id -nG alice | grep -qw wheel")
            machine.fail("id -nG alice | grep -qw docker")

        with subtest("her password is the hash sops decrypted"):
            expected = "${lib.trim (builtins.readFile ./expected-hash)}"
            actual = machine.succeed("getent shadow alice | cut -d: -f2").strip()
            assert actual == expected, f"shadow has {actual!r}"

        with subtest("bob logs in with his initialPassword"):
            machine.wait_until_tty_matches("1", "login: ")
            machine.send_chars("bob\n")
            machine.wait_until_tty_matches("1", "Password: ")
            machine.send_chars("omninix\n")
            machine.wait_until_tty_matches("1", "bob@machine")

        with subtest("Home Manager activated her home"):
            machine.wait_for_unit("home-manager-alice.service")
            machine.succeed("test \"$(cat /home/alice/greeting)\" = hi")

        with subtest("omninix-info runs, and reads the running system"):
            import json
            text = machine.succeed("omninix-info")
            print(text)
            assert "╭" in text and "no reboot needed" in text, text
            info = json.loads(machine.succeed("omninix-info --json"))
            assert info["host"] == "machine", info
            assert info["users"]["alice"]["groups"] == ["wheel"], info
            assert info["rebootNeeded"] is False, info
            assert info["kernel"] == machine.succeed("uname -r").strip(), info
      '';
    };
  }
