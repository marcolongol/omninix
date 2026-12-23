# Packages, overlays and inputs

## Your own packages

```nix
omninix.packagesDir = ./packages;
```

Each file is a package in `callPackage` form:

```nix
# packages/hello-fleet.nix
{writeShellScriptBin}: writeShellScriptBin "hello-fleet" "echo hi"
```

It becomes:

- `pkgs.hello-fleet` on every host and in every home;
- `packages.<system>.hello-fleet`, on systems its `meta.platforms` allows;
- part of `overlays.packages`, for other flakes ([below](#sharing-them)).

Packages can use each other: `{echo-hello, ...}:` gets your own `echo-hello`.
A package that asks for `inputs` gets your flake's:

```nix
{writeText, inputs}: writeText "rev" (inputs.self.rev or "dirty")
```

### From any machine with Nix

`packages.<system>` is an ordinary flake output, so any machine with Nix and
flakes enabled can use your packages, on any distribution or a Mac, without
OmniNix or a host in your fleet:

```sh
nix run github:you/fleet#hello-fleet         # run it once
nix profile add github:you/fleet#hello-fleet # keep it installed
nix profile upgrade hello-fleet              # later, get the newest version
```

(`nix profile add` is `nix profile install` on older Nix.)

- The machine's system has to be in your flake's `systems`, and allowed by the
  package's `meta.platforms`.
- `nix run` starts `meta.mainProgram`, or else the program named like the
  package. Set `meta.mainProgram` when they differ.
- They're built with your nixpkgs and overlays, exactly as on your hosts.
- Packages under `packages/internal/` can be reached this way too: `internal/`
  only keeps them out of [`overlays.packages`](#sharing-them).

[nixievim](https://github.com/marcolongol/nixievim) is a real example, a Neovim
configuration you can try with one command:

```sh
nix run github:marcolongol/nixievim
```

There's no `#name` because it also sets `packages.default` in `perSystem`,
which is what `nix run` uses when you don't name a package:

```nix
perSystem = {self', ...}: {
  packages.default = self'.packages.nixievim;
};
```

## Overlays

```nix
omninix.overlaysDir = ./overlays;
```

Each file is one overlay, applied in name order after your packages, so an
overlay can override them too:

```nix
# overlays/freecad.nix
final: prev: {
  freecad = prev.freecad.overrideAttrs (old: {
    # ...
  });
}
```

To keep several overlays in one file, combine them with
`lib.composeManyExtensions`.

Each overlay is also exported as `overlays.<name>`, for other flakes, except
those under `overlays/internal/`, which your flake uses but doesn't export, like
[other pieces](sharing.md#what-your-flake-exports). `packages` is taken by the
[packages overlay](#sharing-them), so an overlay with that name has to go in
`internal/`.

Another flake's overlays go in `extraOverlays`, by name. They're applied
before your packages and overlays, so yours can override them. One of your
files with the same name replaces it, with a warning:

```nix
omninix.extraOverlays = {
  comin = inputs.comin.overlays.default;
};
```

## Unfree packages

Off by default. For the whole fleet:

```nix
omninix.allowUnfree = true;
```

For one host, set `nixpkgs.config.allowUnfree = true;` in its file instead.

## perSystem `pkgs` (flake-parts)

When you use `packagesDir`, `overlaysDir` or `allowUnfree`, flake-parts'
`perSystem` gets the same package set as your hosts, so dev shells and checks
see your packages:

```nix
perSystem = {pkgs, ...}: {
  devShells.default = pkgs.mkShell {packages = [pkgs.hello-fleet];};
};
```

It's a default: set `_module.args.pkgs` in `perSystem` to use your own.

## A different nixpkgs for one host or user

`hostInputs` and `userInputs` override flake inputs for one host or user.
Everything about it follows: the system (or home), Home Manager, sops-nix, and
the `inputs` its modules receive.

```nix
inputs.nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
inputs.home-manager-unstable = {
  url = "github:nix-community/home-manager";
  inputs.nixpkgs.follows = "nixpkgs-unstable";
};

omninix.hostInputs.pi = {
  nixpkgs = inputs.nixpkgs-unstable;
  home-manager = inputs.home-manager-unstable; # Home Manager must match nixpkgs
};
omninix.userInputs.alice.nixpkgs = inputs.nixpkgs-unstable; # her standalone home
```

A name that isn't a host or user is an error, so a typo can't be ignored.

## Sharing them

`overlays.packages` gives other flakes your packages:

```nix
nixpkgs.overlays = [their-fleet.overlays.packages];
```

It only adds packages: one that would replace a package the other flake
already has fails when used instead of silently changing its systems. Your
`overlaysDir` overlays are exported separately, by name, and can replace
anything: that's what they're for.

A package under `packages/internal/` is `pkgs.<name>` on your hosts and in
`packages.<system>` like the others, but never in `overlays.packages`.

In another flake, a package that asks for `inputs` still gets your flake's, but
is built on the other flake's nixpkgs. (A role or profile is different: in
another flake it [can't read `inputs`](sharing.md#1-no-inputs).) If one of your
inputs tracks a different nixpkgs branch than the other flake, the package may
not evaluate. The other flake fixes that by pointing your input at its own:

```nix
inputs.their-fleet.inputs.nixvim.follows = "nixvim";
```
