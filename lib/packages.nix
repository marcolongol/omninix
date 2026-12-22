{lib}: let
  # `inputs` only when asked for: callPackage rejects arguments a package
  # doesn't take.
  callWithInputs = pkgs: inputs: file:
    pkgs.callPackage file (builtins.intersectAttrs (lib.functionArgs (import file)) {inherit inputs;});

  packagesOverlay = inputs: packages: final: _:
    lib.mapAttrs (_: callWithInputs final inputs) packages;

  exportOverlay = inputs: packages: final: prev:
    lib.mapAttrs (name: file:
      if prev ? ${name}
      then throw "OmniNix: overlays.packages: `${name}` would replace an existing package"
      else callWithInputs final inputs file)
    packages;

  allOverlays = {
    inputs,
    packages,
    overlays,
    extras ? {},
  }:
    map (overlay:
      if lib.isFunction overlay
      then overlay
      else import overlay) (lib.attrValues extras)
    ++ lib.optional (packages != {}) (packagesOverlay inputs packages)
    ++ map import (lib.attrValues overlays);

  nixpkgsModule = {
    overlays,
    allowUnfree,
  }: {
    nixpkgs.overlays = overlays;
    # Only set when on: nixpkgs.config merges without priorities, so `false`
    # here would override a host's own `allowUnfree = true`.
    nixpkgs.config = lib.optionalAttrs allowUnfree {allowUnfree = true;};
  };

  packagesFor = packages: pkgs:
    lib.filterAttrs (_: lib.meta.availableOn pkgs.stdenv.hostPlatform)
    (lib.mapAttrs (name: _: pkgs.${name}) packages);
in {
  inherit packagesOverlay exportOverlay allOverlays nixpkgsModule packagesFor;
}
