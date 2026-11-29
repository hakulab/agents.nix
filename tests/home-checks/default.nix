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

  codexChecks = import ./codex {
    inherit
      pkgs
      lib
      harness
      homeModules
      mkCodexModelCatalog
      ;
  };

  agyChecks = import ./agy {
    inherit
      pkgs
      lib
      harness
      homeModules
      ;
  };

  ompChecks = import ./omp {
    inherit
      pkgs
      lib
      harness
      homeModules
      ;
  };

  oxideCodeChecks = import ./oxide-code {
    inherit
      pkgs
      lib
      harness
      homeModules
      ;
  };

  toolChecks = import ./tools {
    inherit
      pkgs
      lib
      harness
      homeModules
      darwinPkgs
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
  inherit (codexChecks) home-codex home-codex-artifacts;
  inherit (agyChecks) home-agy home-agy-artifacts;
  inherit (ompChecks) home-omp home-omp-artifacts;
  inherit (oxideCodeChecks) home-oxide-code home-oxide-code-artifacts;
  inherit (toolChecks) home-activity-report home-ccusage home-t3code;
}
