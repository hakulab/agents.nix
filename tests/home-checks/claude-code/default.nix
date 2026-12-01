# ==================================================================================================
# Claude Code Home Manager Checks
# ==================================================================================================

{
  lib,
  harness,
  homeManagerModules,
}:

let
  fixtures = import ./fixtures.nix { inherit lib harness homeManagerModules; };
in
{
  home-claude-code = import ./eval.nix { inherit lib harness fixtures; };
  home-claude-code-artifacts = import ./artifacts.nix { inherit harness fixtures; };
}
