{inputs, ...}: let
  lib = import ../lib {inherit inputs;};
in {
  perSystem = {pkgs, ...}: let
    docs = import ../docs/site {inherit pkgs lib inputs;};
  in {
    checks =
      import ../tests {inherit pkgs lib inputs;}
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {inherit docs;};

    packages.docs = docs;
  };
}
