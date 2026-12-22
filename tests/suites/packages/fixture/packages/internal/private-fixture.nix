# Under internal/: ours only. It asks for `inputs` to show that the two are
# independent: a private package gets the flake's inputs like any other.
{
  writeText,
  inputs,
}:
writeText "private-fixture" (toString (inputs ? nixpkgs))
