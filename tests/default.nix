# ==================================================================================================
# Flake Checks
# ==================================================================================================

{
  self,
  pkgs,
  lib,
  devkit,
  dk,
  home-manager,
  flake-catalog,
  agentsLib,
  darwinModules,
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
    inherit
      self
      pkgs
      lib
      devkit
      ;
    inherit (dk) nushell;
    inherit
      home-manager
      flake-catalog
      agentsLib
      darwinPkgs
      repoRoot
      ;
  };

  nuTests = dk.nuTests {
    src = repoRoot;
    libDirs = [
      dk.nuLib
      (lib.path.append repoRoot "scripts/shared/hooks/lib")
    ];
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
        bun test ${lib.path.append repoRoot "scripts"}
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
