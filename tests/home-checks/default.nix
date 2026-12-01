# ==================================================================================================
# Home Manager Module Evaluation Checks
# ==================================================================================================

{
  pkgs,
  lib,
  nushell,
  home-manager,
  homeManagerModules,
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
      homeManagerModules
      ;
  };

  claudeCodeChecks = import ./claude-code {
    inherit lib harness homeManagerModules;
  };

  codexChecks = import ./codex {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      mkCodexModelCatalog
      ;
  };

  agyChecks = import ./agy {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      ;
  };

  ompChecks = import ./omp {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      ;
  };

  oxideCodeChecks = import ./oxide-code {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      ;
  };

  toolChecks = import ./tools {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      darwinPkgs
      ;
  };
in
{
  home-default = import ./bundle.nix {
    inherit lib harness homeManagerModules;
  };

  home-shared = import ./shared.nix {
    inherit lib harness;
  };

  inherit (claudeCodeChecks) home-claude-code home-claude-code-artifacts;
  inherit (codexChecks) home-codex home-codex-artifacts;
  inherit (agyChecks) home-agy home-agy-artifacts;
  inherit (ompChecks) home-omp home-omp-artifacts;
  inherit (oxideCodeChecks) home-oxide-code home-oxide-code-artifacts;
  inherit (toolChecks) home-activity-report home-ccusage home-t3code;
}
