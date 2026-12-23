{
  pkgs,
  inputs,
}: let
  lib = import ../../../lib {inherit inputs;};
  # The NixOS release OmniNix is on, read like release-branch.yml does
  version = lib.removePrefix "nixos-" (lib.importJSON ../../../flake.lock).nodes.nixpkgs.original.ref;
  options = import ./options.nix {inherit pkgs lib inputs version;};
in
  pkgs.runCommand "omninix-docs" {nativeBuildInputs = [pkgs.mdbook];} ''
    # Every release has its own copy of the site, so a branch links to its own
    if grep -nP 'marcolongol\.github\.io/omninix(?!/${lib.escapeRegex version}[/)\]])' \
      ${../../../README.md} ${../../../docs}/*.md; then
      echo "These links should go to marcolongol.github.io/omninix/${version}" >&2
      exit 1
    fi

    mkdir -p src/options
    cp ${./book.toml} book.toml
    cp ${./version-selector.js} version-selector.js
    cp ${./version-selector.css} version-selector.css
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
