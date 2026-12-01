# ==================================================================================================
# oxide-code Home Manager Checks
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
  home-oxide-code = import ./eval.nix { inherit lib harness fixtures; };
  home-oxide-code-artifacts = import ./artifacts.nix { inherit harness fixtures; };
}
