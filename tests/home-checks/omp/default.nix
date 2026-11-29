# ==================================================================================================
# OMP Home Manager Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeModules,
}:

let
  fixtures = import ./fixtures.nix {
    inherit
      pkgs
      lib
      harness
      homeModules
      ;
  };
in
{
  home-omp = import ./eval.nix { inherit lib harness fixtures; };
  home-omp-artifacts = import ./artifacts.nix { inherit harness fixtures; };
}
