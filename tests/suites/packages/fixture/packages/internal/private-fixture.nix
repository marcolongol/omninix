{
  writeText,
  inputs,
}:
writeText "private-fixture" (toString (inputs ? nixpkgs))
