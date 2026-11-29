# ==================================================================================================
# Peripheral Home Manager Module Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeModules,
  darwinPkgs,
}:

let
  inherit (harness) check;

  fixtures = import ./fixtures.nix {
    inherit
      lib
      harness
      homeModules
      darwinPkgs
      ;
  };

  inherit (fixtures)
    desktopCfg
    headlessCfg
    headlessServeCfg
    darwinCfg
    ;

  hasPkgPrefix = prefix: packages: lib.any (pkg: lib.hasPrefix prefix (pkg.name or "")) packages;

  integrationChecks = [
    {
      name = "shared peripheral profiles have no failing assertions";
      ok =
        lib.all (a: a.assertion) desktopCfg.assertions
        && lib.all (a: a.assertion) headlessCfg.assertions
        && lib.all (a: a.assertion) headlessServeCfg.assertions
        && lib.all (a: a.assertion) darwinCfg.assertions;
    }
  ];
in
check "home-peripheral-tools" (
  integrationChecks
  ++ import ./acp.nix { inherit lib fixtures hasPkgPrefix; }
  ++ import ./activity-report.nix fixtures
  ++ import ./agent-project-move.nix fixtures
  ++ import ./ccusage.nix {
    inherit
      lib
      harness
      homeModules
      fixtures
      ;
  }
  ++ import ./ctx7.nix { inherit lib fixtures hasPkgPrefix; }
  ++ import ./t3code.nix {
    inherit
      pkgs
      lib
      harness
      homeModules
      darwinPkgs
      fixtures
      hasPkgPrefix
      ;
  }
  ++ import ./workmux.nix { inherit lib fixtures; }
)
