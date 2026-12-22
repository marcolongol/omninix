# nixpkgs' lib, extended with the `omninix` namespace. Each file under lib/
# gets `final` (the finished, extended lib) as its `lib`, so files can call
# each other through `lib.omninix.*`.
#
# Internal: OmniNix's supported interface is the flake module
# (flakeModules.default), which uses this lib by closure, and the flake's
# `lib.discover` (modules/flake), the one function exported from here.
#
# The files, in the order a flake's settings flow through them:
{inputs}:
inputs.nixpkgs.lib.extend (final: _: {
  omninix =
    # directories -> pieces ({ name = path; }), internal/, role halves
    (import ./discovery.nix {lib = final;})
    # misspelt names in per-host and per-user maps
    // (import ./names.nix {lib = final;})
    # another flake's pieces, and the guard on borrowed `inputs`
    // (import ./sharing.nix {lib = final;})
    # packages and overlays
    // (import ./packages.nix {lib = final;})
    # settings -> the fleet: every default, merged pieces, collected errors
    // (import ./fleet.nix {lib = final;})
    # the fleet -> NixOS and nix-darwin systems
    // (import ./hosts.nix {lib = final;})
    # the fleet -> standalone homes
    // (import ./home.nix {lib = final;})
    // {
      # OmniNix's own commit, for omninix-info: these are OmniNix's inputs,
      # not a consumer's.
      revision = inputs.self.shortRev or inputs.self.dirtyShortRev or "unknown";
    };
})
