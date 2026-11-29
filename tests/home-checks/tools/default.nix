# ==================================================================================================
# Peripheral Tool Home Manager Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeModules,
  darwinPkgs,
}:

{
  home-activity-report = import ./activity-report.nix {
    inherit lib harness homeModules;
  };

  home-ccusage = import ./ccusage.nix {
    inherit lib harness homeModules;
  };

  home-t3code = import ./t3code.nix {
    inherit
      pkgs
      lib
      harness
      homeModules
      darwinPkgs
      ;
  };
}
