# Passwords and secrets

OmniNix doesn't manage passwords or secrets: use NixOS's own options, and any
secrets tool or none.

## Passwords

Either a first password, used once when the account is created and changed with
`passwd` after:

```nix
users.users.alice.initialPassword = "omninix";
```

It's in plain text in your flake and in the machine's Nix store, which every
user on it can read. Or keep the password in the config, as a hash in a file
from your secrets tool:

```nix
users.mutableUsers = false; # the config's password wins over `passwd`
users.users.alice.hashedPasswordFile = "/run/agenix/alice";
```

## Secrets

sops-nix, agenix and the rest are [third-party modules](third-party-modules.md):
import them fleet-wide by name. For example, sops-nix on every host and in every
home:

```nix
omninix = {
  extraNixosModules.sops = inputs.sops-nix.nixosModules.sops;
  extraDarwinModules.sops = inputs.sops-nix.darwinModules.sops; # with Macs
  extraHomeModules.sops = inputs.sops-nix.homeManagerModules.sops;
};
```

### A password from sops

Encrypt a hash (`mkpasswd -m yescrypt` makes one) under any name, and point NixOS
at it:

```nix
# hosts/laptop/default.nix
{config, ...}: {
  sops.secrets.alice-password = {
    sopsFile = ../../secrets/laptop.yaml;
    neededForUsers = true; # decrypt it before accounts are created
  };
  users.mutableUsers = false;
  users.users.alice.hashedPasswordFile = config.sops.secrets.alice-password.path;
}
```
