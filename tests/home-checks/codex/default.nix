# ==================================================================================================
# Codex Home Manager Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
  mkCodexModelCatalog,
}:

let
  fixtures = import ./fixtures.nix {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      mkCodexModelCatalog
      ;
  };
in
{
  home-codex = import ./eval.nix { inherit lib harness fixtures; };
  home-codex-artifacts = import ./artifacts.nix { inherit lib harness fixtures; };
}
