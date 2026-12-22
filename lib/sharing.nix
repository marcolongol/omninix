{lib}: let
  newExtras = kind: ours: extra: let
    clashes = lib.attrNames (builtins.intersectAttrs ours extra);
  in
    lib.warnIf (clashes != [])
    "OmniNix: your ${kind} replace the extra ${kind} for: ${toString clashes}"
    (removeAttrs extra clashes);

  withExtras = kind: ours: extra: ours // newExtras kind ours extra;

  # A piece from another flake that asks for `inputs` would silently get
  # ours: make reading them throw instead.
  borrow = kind: name: piece: let
    isFile = builtins.isPath piece || builtins.isString piece;
    module =
      if isFile
      then import piece
      else piece;
    args = lib.optionalAttrs (lib.isFunction module) (lib.functionArgs module);
    id =
      if isFile
      then toString piece
      else "omninix-borrowed-${kind}-${name}";
  in
    if !(args ? inputs)
    then piece
    else {
      key = id;
      _file = id;
      imports = [
        # setFunctionArgs keeps the argument names, so the module system still
        # passes them.
        (lib.setFunctionArgs (moduleArgs:
          module (moduleArgs
            // {
              inputs = throw ''
                OmniNix: ${kind}.${name} comes from another flake and reads `inputs`, which only
                that flake has. It isn't shareable as is: pass what it needs some other way.'';
            }))
        args)
      ];
    };
in {
  inherit newExtras withExtras borrow;
}
