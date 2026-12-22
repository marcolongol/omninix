{
  writeText,
  inputs,
}:
writeText "inputs-fixture" (toString (inputs ? nixpkgs))
