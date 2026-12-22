{
  lib,
  inputs,
  ...
}: let
  inherit (lib.omninix) discoverNixFiles scanNixFiles;
  markers = ["default.nix"];
in {
  testFindsFilesAndMarkedDirectories = {
    expr = discoverNixFiles markers ./fixtures;
    expected = {
      plain = ./fixtures/plain.nix;
      with-default = ./fixtures/with-default;
    };
  };

  testValuesArePaths = {
    expr = lib.all builtins.isPath (lib.attrValues (discoverNixFiles markers ./fixtures));
    expected = true;
  };

  testOtherMarkers = {
    expr = lib.attrNames (discoverNixFiles ["other.nix"] ./fixtures);
    expected = ["no-marker" "plain"];
  };

  testMissingDirectoryIsEmpty = {
    expr = discoverNixFiles markers ./does-not-exist;
    expected = {};
  };

  testLibOutput = {
    expr = inputs.self.lib.discover ./fixtures;
    expected = discoverNixFiles markers ./fixtures;
  };

  testScanReportsClashes = {
    expr = (scanNixFiles markers ./clash).clashes;
    expected = ["foo"];
  };

  testClashThrows = {
    expr = (builtins.tryEval (discoverNixFiles markers ./clash)).success;
    expected = false;
  };
}
