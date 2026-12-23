{inputs, ...}: let
  lib = import ../lib {inherit inputs;};
in {
  perSystem = {
    pkgs,
    self',
    ...
  }: {
    checks =
      import ../tests {inherit pkgs lib inputs;}
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {inherit (self'.packages) docs;};
  };
}
