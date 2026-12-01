# ==================================================================================================
# Antigravity CLI Home Manager Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
}:

let
  fixtures = import ./fixtures.nix {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      ;
  };
in
{
  home-agy = import ./eval.nix { inherit lib harness fixtures; };
  home-agy-artifacts = import ./artifacts.nix { inherit harness fixtures; };
}
