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

## sops files by name

OmniNix ships a `sops` role and profile, both off until you enable them, that
find your sops files by name. Import sops-nix as above, then add them:

```nix
omninix = {
  extraRoles = {inherit (inputs.omninix.roles) sops;};
  extraProfiles = {inherit (inputs.omninix.profiles) sops;};
};
```

```nix
# hosts/laptop/default.nix
roles.sops = {
  enable = true;
  dir = ../../secrets;
};
```

```nix
# users/alice.nix
profiles.sops = {
  enable = true;
  dir = ../secrets;
};
```

Each file is used only if it exists:

| File in `dir` | Becomes | From |
|---|---|---|
| `<host>.yaml` | the host's default sops file | the role |
| `shared.yaml` | a secret on the host for each top-level key | the role |
| `users/<user>.yaml` | the user's default sops file in Home Manager | the profile |

So `sops.secrets.wifi-psk = {};` reads from the host's own file, and a secret in
`shared.yaml` needs no declaration. Add its settings as usual
(`sops.secrets.wifi-psk.owner = "wpa_supplicant";`).

**Every host with the role on must be able to decrypt `shared.yaml`**, or it
fails to activate. Leave the role off on a host that can't.
