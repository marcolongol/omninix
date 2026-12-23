{inputs}:
inputs.nixpkgs.lib.extend (final: _: {
  omninix =
    (import ./discovery.nix {lib = final;})
    // (import ./names.nix {lib = final;})
    // (import ./sharing.nix {lib = final;})
    // (import ./packages.nix {lib = final;})
    // (import ./fleet.nix {lib = final;})
    // (import ./hosts.nix {lib = final;})
    // (import ./home.nix {lib = final;})
    // {
      # OmniNix's own commit and packages: `inputs` here are its own, not a
      # consumer's.
      revision = inputs.self.shortRev or inputs.self.dirtyShortRev or "unknown";
      ownPackages = inputs.self.overlays.packages;
    };
})
