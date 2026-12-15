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
    inherit home-manager homeManagerModules darwinPkgs;
  };

  nuTests = dk.nuTests {
    src = repoRoot;
    runtimeInputs = [
      pkgs.direnv
      pkgs.git
      pkgs.nixfmt
      pkgs.prek
    ];
  };

  tsTests =
    pkgs.runCommand "ts-tests"
      {
        nativeBuildInputs = [ pkgs.bun ];
      }
      ''
        bun test ${../scripts/omp}/file-formatter.test.ts ${../scripts/omp}/agent-memory.test.ts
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
