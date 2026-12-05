# ==================================================================================================
# Flake Checks
# ==================================================================================================

{
  pkgs,
  lib,
  dk,
  home-manager,
  agentsLib,
  darwinModules,
  homeManagerModules,
  nuLibDirs,
  darwinPkgs,
  repoRoot,
}:

let
  libChecks = import ./lib-checks {
    inherit pkgs lib agentsLib;
  };

  darwinChecks = import ./darwin-checks {
    inherit pkgs lib darwinModules;
  };

  homeChecks = import ./home-checks {
    inherit pkgs lib;
    inherit (dk) nushell;
    inherit home-manager homeManagerModules;
    mkCodexModelCatalog = import ../modules/home/codex/models.nix;
    inherit darwinPkgs;
  };

  nuTests = dk.nuTests {
    src = repoRoot;
    runtimeInputs = [
      pkgs.direnv
      pkgs.git
      pkgs.nixfmt
      pkgs.prek
    ];
    libDirs = nuLibDirs;
  };

  tsTests =
    pkgs.runCommand "ts-tests"
      {
        nativeBuildInputs = [ pkgs.bun ];
      }
      ''
        bun test ${../scripts/omp}/file-formatter.test.ts
        touch "$out"
      '';
in
libChecks
// darwinChecks
// homeChecks
// {
  nu-tests = nuTests;
  ts-tests = tsTests;
}
