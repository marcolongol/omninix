{
  pkgs,
  inputs,
}: let
  lib = import ../../../lib {inherit inputs;};
  options = import ./options.nix {inherit pkgs lib inputs;};
in
  pkgs.runCommand "omninix-docs" {nativeBuildInputs = [pkgs.mdbook];} ''
    mkdir -p src/options
    cp ${./book.toml} book.toml
    cp ${./SUMMARY.md} src/SUMMARY.md
    cp ${../../../docs}/*.md src/
    cp -r ${../../../docs/assets} src/assets

    # GitHub links point between the README and docs/; on the site they're
    # all pages of one book.
    sed 's#](docs/#](#g' ${../../../README.md} > src/introduction.md
    sed -i 's#](\.\./README\.md#](introduction.md#g' src/*.md

    ${lib.concatStrings (lib.mapAttrsToList (name: doc: ''
        {
          printf '# %s\n\n%s\n\n' ${lib.escapeShellArg doc.title} ${lib.escapeShellArg doc.intro}
          cat ${doc.page}
        } > src/options/${name}.md
      '')
      options)}

    mdbook build --dest-dir $out
  ''
