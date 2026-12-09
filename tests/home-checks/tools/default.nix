# ==================================================================================================
# Peripheral Tool Home Manager Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
  darwinPkgs,
}:

{
  home-activity-report = import ./activity-report.nix {
    inherit harness homeManagerModules;
  };

  home-ccusage = import ./ccusage.nix {
    inherit harness homeManagerModules;
  };

  home-t3code = import ./t3code.nix {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      darwinPkgs
      ;
  };
}
