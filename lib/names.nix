{lib}: let
  unknownNames = known: given: lib.attrNames (removeAttrs given (lib.attrNames known));

  unknownNamesIn = known: maps: lib.filterAttrs (_: names: names != []) (lib.mapAttrs (_: unknownNames known) maps);
in {
  inherit unknownNames unknownNamesIn;
}
