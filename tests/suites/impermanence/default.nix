{
  lib,
  inputs,
  evalHosts,
  failures,
  ...
}: let
  role = inputs.self.roles.impermanent;

  host = {
    withImpermanence ? true,
    extra ? {},
  }:
    (evalHosts {
      hosts.h = {
        imports = [extra];
        roles.impermanent.enable = true;
        fileSystems."/" = {
          device = "/dev/disk/by-label/nixos";
          fsType = "btrfs";
          options = ["subvol=root"];
        };
        fileSystems."/persist" = {
          device = "/dev/disk/by-label/nixos";
          fsType = "btrfs";
          options = ["subvol=persist"];
        };
        omninix.hostUsers.alice.enable = true;
        users.users.alice.hashedPassword = "$y$fake";
      };
      roles.impermanent = role;
      nixosModules = lib.optionalAttrs withImpermanence {inherit (inputs.impermanence.nixosModules) impermanence;};
      users.alice = {omninix.persistence.directories = [".ssh"];};
    }).h;

  persisted = config: let
    p = config.environment.persistence."/persist";
  in {
    directories = map (d: d.directory) p.directories;
    files = map (f: f.file) p.files;
  };

  wipe = extra:
    host {
      extra = {
        imports = [extra];
        roles.impermanent.wipe.enable = true;
      };
    };
in {
  testShipped = {
    expr = lib.attrNames inputs.self.roles;
    expected = ["impermanent" "sops"];
  };

  testSystemPaths = {
    expr = persisted (host {
      extra = {
        omninix.persistence = {
          directories = ["/var/lib/docker"];
          files = ["/etc/adjtime"];
        };
      };
    });
    expected = {
      directories = ["/var/log" "/var/lib/nixos" "/var/lib/docker"];
      files = ["/etc/machine-id" "/etc/adjtime"];
    };
  };

  testServicePaths = {
    expr =
      (persisted (host {
        extra = {
          networking.networkmanager.enable = true;
          hardware.bluetooth.enable = true;
          roles.impermanent.persistCoredumps = true;
        };
      })).directories;
    expected = ["/var/log" "/var/lib/bluetooth" "/var/lib/nixos" "/var/lib/systemd/coredump" "/etc/NetworkManager/system-connections"];
  };

  testPersistNeededForBoot = {
    expr = (host {}).fileSystems."/persist".neededForBoot;
    expected = true;
  };

  testHomePaths = {
    expr = map (d: d.directory) (host {}).home-manager.users.alice.home.persistence."/persist".directories;
    expected = [".ssh"];
  };

  testHomeModes = {
    expr = let
      p =
        (host {
          extra.home-manager.users.alice.omninix.persistence = {
            directories = [
              {
                directory = "Public";
                mode = "0755";
              }
            ];
            files = [
              ".config/app.json"
              {
                file = ".cache/app.json";
                parentDirectory.mode = "0755";
              }
            ];
          };
        }).home-manager.users.alice.home.persistence."/persist";
    in {
      directories = lib.listToAttrs (map (d: lib.nameValuePair d.directory d.mode) p.directories);
      files = lib.listToAttrs (map (f: lib.nameValuePair f.file f.parentDirectory.mode) p.files);
    };
    expected = {
      directories = {
        ".ssh" = "0700";
        "Public" = "0755";
      };
      files = {
        ".config/app.json" = "0700";
        ".cache/app.json" = "0755";
      };
    };
  };

  testSystemSettings = {
    expr = let
      p =
        (host {
          extra.omninix.persistence = {
            directories = [
              "/var/lib/docker"
              {
                directory = "/var/lib/app";
                mode = "0700";
              }
            ];
            files = [
              {
                file = "/etc/app.key";
                parentDirectory.mode = "0700";
              }
            ];
          };
        }).environment.persistence."/persist";
      dirs = lib.listToAttrs (map (d: lib.nameValuePair d.directory d.mode) p.directories);
    in {
      docker = dirs."/var/lib/docker";
      app = dirs."/var/lib/app";
      key = (lib.findFirst (f: f.file == "/etc/app.key") null p.files).parentDirectory.mode;
    };
    expected = {
      docker = "0755";
      app = "0700";
      key = "0700";
    };
  };

  testStandaloneHomeHasOption = {
    expr =
      (lib.omninix.mkHomeConfigurations {
        inherit inputs;
        users.alice = {omninix.persistence.directories = [".ssh"];};
      }).alice.config.omninix.persistence.directories;
    expected = [".ssh"];
  };

  testHostKeysInPersist = {
    expr = map (k: k.path) (host {extra = {services.openssh.enable = true;};}).services.openssh.hostKeys;
    expected = ["/persist/etc/ssh/ssh_host_rsa_key" "/persist/etc/ssh/ssh_host_ed25519_key"];
  };

  testNeedsImpermanence = {
    expr = map (lib.hasPrefix "OmniNix: roles.impermanent needs impermanence's NixOS module") (failures (host {withImpermanence = false;}));
    expected = [true];
  };

  testWipeNeedsAcknowledgement = {
    expr = map (lib.hasInfix "acknowledgeDataLoss") (failures (wipe {boot.initrd.systemd.enable = true;}));
    expected = [true];
  };

  testWipeReady = {
    expr = let
      c = wipe {
        boot.initrd.systemd.enable = true;
        roles.impermanent.wipe.acknowledgeDataLoss = true;
      };
    in {
      failures = failures c;
      unit = c.boot.initrd.systemd.services ? rollback-root;
      check = c.systemd.services ? rollback-root-check;
    };
    expected = {
      failures = [];
      unit = true;
      check = true;
    };
  };

  testWipeWarnsAboutLockout = {
    expr = let
      warned = extra:
        lib.any (lib.hasInfix "no password in the config for bob")
        (wipe {
          imports = [extra];
          omninix.hostUsers.bob.enable = true;
        })
        .warnings;
      key = {users.users.bob.openssh.authorizedKeys.keys = ["ssh-ed25519 fake"];};
    in {
      nothing = warned {};
      password = warned {users.users.bob.initialPassword = "x";};
      key = warned {
        imports = [key];
        services.openssh.enable = true;
      };
      keyWithoutSshd = warned key;
      noWipe = warned {roles.impermanent.wipe.enable = lib.mkForce false;};
    };
    expected = {
      nothing = true;
      password = false;
      key = false;
      keyWithoutSshd = true;
      noWipe = false;
    };
  };

  testWipeGuards = {
    expr = let
      ready = {
        boot.initrd.systemd.enable = true;
        roles.impermanent.wipe.acknowledgeDataLoss = true;
      };
      messagesFor = extra: map (m: lib.last (lib.splitString "wipe: " m)) (failures (wipe {imports = [ready extra];}));
    in {
      ext4 = messagesFor {fileSystems."/".fsType = lib.mkForce "ext4";};
      nested = messagesFor {fileSystems."/".options = lib.mkForce ["subvol=root/nested"];};
      overlap = messagesFor {
        fileSystems."/home" = {
          device = "/dev/disk/by-label/nixos";
          fsType = "btrfs";
          options = ["subvol=root/home"];
        };
      };
    };
    expected = {
      ext4 = ["fileSystems.\"/\" must be btrfs."];
      nested = ["fileSystems.\"/\" must mount exactly one top-level subvolume via subvol=<name> (subvolid= only, the top level, or nested names are refused)."];
      overlap = ["the root subvolume (or one nested under it) is also mounted at /home; wiping would destroy it."];
    };
  };
}
