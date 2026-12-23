![OmniNix](docs/assets/banner.png)

# OmniNix

[![CI](https://img.shields.io/github/actions/workflow/status/marcolongol/omninix/ci.yml?branch=main&label=CI&style=flat-square)](https://github.com/marcolongol/omninix/actions/workflows/ci.yml?query=branch%3Amain)
[![Release](https://img.shields.io/github/v/release/marcolongol/omninix?include_prereleases&sort=semver&style=flat-square)](https://github.com/marcolongol/omninix/releases)
[![License](https://img.shields.io/github/license/marcolongol/omninix?style=flat-square)](LICENSE)
[![Renovate](https://img.shields.io/badge/renovate-enabled-brightgreen?logo=renovatebot&style=flat-square)](https://github.com/marcolongol/omninix/issues/12)
<br>
[![Built with Nix](https://img.shields.io/badge/built%20with-Nix-5277C3?logo=nixos&logoColor=white&style=flat-square)](https://nixos.org)
[![nixpkgs](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Fmarcolongol%2Fomninix%2Fmain%2Fflake.lock&query=%24.nodes.nixpkgs.original.ref&label=nixpkgs&logo=nixos&logoColor=white&color=5277C3&style=flat-square)](flake.nix)

Run a fleet of NixOS machines, Macs and Home Manager users from a few plain
directories: **hosts**, **users**, **roles** and **profiles**. Share what's
worth sharing (roles, modules, packages) from the same directories, between
your own flakes or with anyone's. Secure defaults included.

```bash
nix flake init -t github:marcolongol/omninix
```

Documentation: **[marcolongol.github.io/omninix/26.11](https://marcolongol.github.io/omninix/26.11)**

## What it looks like

```
my-fleet/
├── flake.nix              # inputs and one omninix block
├── hosts/laptop/          # a machine: becomes nixosConfigurations.laptop
├── users/alice.nix        # a person's Home Manager config
├── roles/docker.nix       # what a machine does      (roles.docker.enable)
└── profiles/developer.nix # how a person likes it    (profiles.developer.enable)
```

Drop a file in one of those directories and it's part of the fleet. Every file
is an ordinary NixOS or Home Manager module; there's no list to keep in sync
and no new syntax.

```nix
# flake.nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    flake-parts.url = "github:hercules-ci/flake-parts";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    omninix = {
      url = "github:marcolongol/omninix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
  };

  outputs = {flake-parts, omninix, ...} @ inputs:
    flake-parts.lib.mkFlake {inherit inputs;} {
      imports = [omninix.flakeModules.default];
      systems = ["x86_64-linux"];

      omninix = {
        hostsDir = ./hosts;
        usersDir = ./users;
        rolesDir = ./roles;
        profilesDir = ./profiles;
      };
    };
}
```

```nix
# hosts/laptop/default.nix
{
  imports = [./hardware-configuration.nix];
  system.stateVersion = "26.11";

  roles.docker.enable = true;

  omninix.hostUsers.alice = {
    enable = true;
    extraGroups = ["wheel" "docker"]; # privileged groups are always opt-in
  };
}
```

That's a fleet: `nixosConfigurations.laptop` (hostname `laptop`, from the
directory), with Alice's home on it, and `homeConfigurations.alice` for her
environment on any other machine.

## What a directory gives you

Point `omninix.*Dir` at a directory, and each file in it is wired everywhere
it belongs:

| A file in | Gives you |
|---|---|
| `hosts/` | `nixosConfigurations.<name>` (`darwinConfigurations` for a Mac), with its hostname and platform set |
| `users/` | that person's home on every host that enables them, and `homeConfigurations.<name>` |
| `roles/`, `profiles/` | a module every host, or every home, imports, off until enabled |
| `modules/nixos/`, `modules/darwin/`, `modules/home/` | an always-on module in every host, Mac or home |
| `packages/` | `pkgs.<name>` on every host and in every home, and `packages.<system>.<name>` |
| `overlays/` | an overlay applied to all of those package sets |
| `secrets/` | with sops-nix: each user's password, and a default secrets file per host and per user |

Nothing is wired by hand: no entry per host in `flake.nix`, no `specialArgs`,
no Home Manager or sops-nix module to import, no overlay list repeated for
hosts, homes and `perSystem`. Your flake's `inputs` arrive as an argument in
every piece.

## Share it

Roles, profiles, modules, packages and overlays are also exported, from the
same directories. A flake doesn't need machines for that: this one only ships
an editor.

```nix
# my-editor/flake.nix
omninix = {
  packagesDir = ./packages;        # packages.<system>.my-editor, overlays.packages
  homeModulesDir = ./modules/home; # homeModules.my-editor
};
```

Any machine with Nix can use the packages, no OmniNix or NixOS needed:
`nix run github:you/my-editor#my-editor` runs one, and `nix profile add`
installs it ([more](docs/packages.md#from-any-machine-with-nix)).

A fleet takes pieces by name, so nothing appears on its machines unasked:

```nix
# my-fleet/flake.nix
omninix = {
  extraHomeModules = {inherit (inputs.my-editor.homeModules) my-editor;};
  extraOverlays.my-editor = inputs.my-editor.overlays.packages;
};
```

A fleet shares its own roles, profiles, modules and overlays the same way,
and keeps what's private under `internal/`. The exports are ordinary flake
outputs, so a flake that doesn't use OmniNix can import them too. More in
[Sharing between flakes](docs/sharing.md).

## In use

- **[nix-config](https://github.com/marcolongol/nix-config)**: a fleet. Five
  NixOS hosts (laptops, a desktop, a VM and WSL), with secrets, impermanence
  and root wipe, and third-party modules through `extra*`.
- **[nixievim](https://github.com/marcolongol/nixievim)**: a flake that only
  shares. A Neovim configuration with no hosts: its packages, their overlay
  and a Home Manager module, which nix-config uses. Try it on any machine with
  Nix: `nix run github:marcolongol/nixievim`.

## Add a piece

Every piece has a template, so growing the fleet is one command:

```bash
nix flake new -t github:marcolongol/omninix#host        hosts/server
nix flake new -t github:marcolongol/omninix#darwin-host hosts/macbook
nix flake new -t github:marcolongol/omninix#user        users/bob
nix flake new -t github:marcolongol/omninix#role        roles/webserver
nix flake new -t github:marcolongol/omninix#profile     profiles/gaming
```

The directory you give is the piece's name: `hosts/server` is a host called
`server`. There's nothing to register; it's part of the fleet as soon as it
exists.

## Secure by default

- **No password, no build.** A host where an active user has no password
  doesn't evaluate, and the error says how to fix it.
- **No privileged groups by default.** `wheel`, `docker` and friends are
  granted per user, never implicitly.
- **Accounts come from the config.** A password changed in your secrets
  reaches the machine on the next switch.
- **Unfree software is off** until you turn it on.

## Guides

1. [Getting started](docs/getting-started.md): from the template to a first switch.
2. [Hosts, users, roles and profiles](docs/pieces.md): how a fleet is put together.
3. [Macs](docs/macs.md): nix-darwin hosts from the same directories.
4. [Passwords and secrets](docs/secrets.md): sops-nix by convention, or your own.
5. [Impermanence and root wipe](docs/impermanence.md): keep `/persist`, wipe the rest.
6. [Packages, overlays and inputs](docs/packages.md): your packages everywhere, a different nixpkgs per host.
7. [Containers and images](docs/containers.md): distroless images from your packages, hosts as Proxmox LXC containers.
8. [Sharing between flakes](docs/sharing.md): use other flakes' pieces, share yours, or build a flake that only shares.
9. [Third-party modules](docs/third-party-modules.md): disko, stylix and the rest.
10. [Deploying](docs/deployment.md): over SSH, with comin, or deploy-rs.
11. [Migrating an existing flake](docs/migrating.md): one host at a time, proving nothing changed.

[Reference](docs/reference.md): outputs, defaults, and every option.

## Scope and alternatives

OmniNix is for a **fleet of NixOS machines and Macs with Home Manager users**,
and for the flakes that share pieces with one, on flake-parts. Everything is the stock module system (options, `mkIf`,
merging, assertions), so there's nothing to learn beyond the directory layout.

If you're coming from Ansible, the layout will feel familiar: hosts are your
inventory and roles are your roles. The difference is that each machine is
built from a full description of itself instead of a playbook run against it,
which is what got me here.

Other projects may fit better:

- **[Blueprint](https://github.com/numtide/blueprint)**: folders mapped straight
  to flake outputs, with no module layer of its own. Lighter.
- **[Clan](https://clan.lol)**: a full fleet manager with an inventory, built-in
  secrets, and install and update commands. More opinionated, with its own
  model to adopt.
- **[den](https://github.com/denful/den)**: aspect-oriented. One feature
  described once across NixOS, nix-darwin and Home Manager.
- **[nixos-unified](https://github.com/srid/nixos-unified)**: also a flake-parts
  module. Wires hosts, homes, modules, packages and overlays from directories,
  and leaves users, roles and secrets to you.
- **[ez-configs](https://github.com/ehllie/ez-configs)**: also a flake-parts
  module. Directories to NixOS, nix-darwin and Home Manager configurations and
  modules. Smaller in scope.
- **[Snowfall Lib](https://github.com/snowfallorg/lib)**: directory conventions
  for systems, homes, modules and packages, on its own `mkFlake`.

## Versions

OmniNix follows NixOS releases. `release-26.11` works with NixOS 26.11, Home
Manager `release-26.11` and nix-darwin `nix-darwin-26.11`: pin it as above,
and move to the next one when you upgrade NixOS.

Changes land on `main` first. While `main` is on the current NixOS release,
`release-26.11` moves with it; once `main` moves to the next release,
`release-26.11` only gets fixes. Each release of the branch (26.11.0, 26.11.1
and so on) is tagged, with its notes on
[GitHub](https://github.com/marcolongol/omninix/releases). The documentation
has a version selector, with one version per release branch.

`nixos-unstable` isn't a release OmniNix follows, but it's tested: every check
also runs against it, with Home Manager and nix-darwin master, twice a week.
On unstable, pin the latest OmniNix release branch too; what breaks is fixed on
`main`.

Everything is tested against nix-darwin hosts and standalone Home Manager too.
Feedback and ideas are welcome in the issues.

## License

MIT
