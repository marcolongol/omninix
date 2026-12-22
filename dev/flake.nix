# A `follows` here can't reach the main flake's inputs, so these keep their
# own nixpkgs pins.
{
  inputs = {
    home-manager.url = "github:nix-community/home-manager/release-26.11";
    nix-darwin.url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
    sops-nix.url = "github:Mic92/sops-nix";
    impermanence.url = "github:nix-community/impermanence";
  };

  outputs = _: {};
}
