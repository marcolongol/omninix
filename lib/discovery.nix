{lib}: let
  scanNixFiles = markers: dir: let
    entries =
      if dir != null && builtins.pathExists dir
      then builtins.readDir dir
      else {};

    isNixFile = name: type: type == "regular" && lib.hasSuffix ".nix" name;
    isMarkedDir = name: type:
      type == "directory" && lib.any (m: builtins.pathExists (dir + "/${name}/${m}")) markers;

    # `dir + "/x"` stays a path. "${dir}/x" would be a string naming a store
    # copy of `dir` alone, so a piece couldn't import anything outside it.
    files = lib.mapAttrs' (name: _: lib.nameValuePair (lib.removeSuffix ".nix" name) (dir + "/${name}")) (lib.filterAttrs isNixFile entries);
    dirs = lib.mapAttrs (name: _: dir + "/${name}") (lib.filterAttrs isMarkedDir entries);
  in {
    pieces = files // dirs;
    clashes = lib.attrNames (builtins.intersectAttrs files dirs);
  };

  discoverNixFiles = markers: dir: let
    scan = scanNixFiles markers dir;
  in
    if scan.clashes != []
    then throw "OmniNix: ${toString dir} has both a file and a directory named: ${toString scan.clashes}"
    else scan.pieces;

  discoverPieces = markers: dir: let
    top = removeAttrs (discoverNixFiles markers dir) ["internal"];
    internal = lib.optionalAttrs (dir != null) (discoverNixFiles markers (dir + "/internal"));
    clashes = lib.attrNames (builtins.intersectAttrs top internal);
  in
    if clashes != []
    then throw "OmniNix: ${toString dir} and its internal/ both define: ${toString clashes}"
    else {
      all = top // internal;
      exportable = top;
    };

  splitRoles = roles: let
    isDir = role: (builtins.isPath role || builtins.isString role) && builtins.readFileType role == "directory";
    has = file: path: isDir path && builtins.pathExists (path + "/${file}");
  in {
    nixos = lib.filterAttrs (_: role: !(isDir role) || has "default.nix" role) roles;
    darwin = lib.mapAttrs (_: dir: dir + "/darwin.nix") (lib.filterAttrs (_: has "darwin.nix") roles);
  };
in {
  inherit scanNixFiles discoverNixFiles discoverPieces splitRoles;
}
