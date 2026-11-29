# ==================================================================================================
# Codex Home Manager Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeModules,
  mkCodexModelCatalog,
}:

let
  fixtures = import ./fixtures.nix {
    inherit
      pkgs
      lib
      harness
      homeModules
      mkCodexModelCatalog
      ;
  };
in
{
  home-codex = import ./eval.nix { inherit lib harness fixtures; };
  home-codex-artifacts = import ./artifacts.nix { inherit lib harness fixtures; };
}
