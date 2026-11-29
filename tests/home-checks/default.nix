# ==================================================================================================
# Home Manager Module Evaluation Checks
# ==================================================================================================

{
  pkgs,
  lib,
  nushell,
  home-manager,
  homeModules,
  mkCodexModelCatalog,
  darwinPkgs,
}:

let
  harness = import ./harness.nix {
    inherit
      pkgs
      lib
      nushell
      home-manager
      homeModules
      ;
  };

  claudeCodeChecks = import ./claude-code {
    inherit lib harness homeModules;
  };

  agyChecks = import ./agy {
    inherit
      pkgs
      lib
      harness
      homeModules
      ;
  };
in
{
  home-default = import ./bundle.nix {
    inherit lib harness homeModules;
  };

  home-shared = import ./shared.nix {
    inherit lib harness;
  };

  inherit (claudeCodeChecks) home-claude-code home-claude-code-artifacts;

  home-codex = import ./codex.nix {
    inherit
      pkgs
      lib
      harness
      homeModules
      mkCodexModelCatalog
      ;
  };

  home-omp = import ./omp.nix {
    inherit
      lib
      harness
      homeModules
      ;
  };

  inherit (agyChecks) home-agy home-agy-artifacts;

  home-oxide-code = import ./oxide-code.nix {
    inherit lib harness homeModules;
  };

  home-peripheral-tools = import ./tools.nix {
    inherit
      pkgs
      lib
      harness
      homeModules
      darwinPkgs
      ;
  };
}
