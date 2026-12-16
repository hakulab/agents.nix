# ==================================================================================================
# Activity Report Home Manager Evaluation Checks
# ==================================================================================================

{
  harness,
  homeManagerModules,
}:

let
  inherit (harness) check mkEval;

  workmuxCfg = mkEval {
    modules = [
      homeManagerModules.activity-report
      homeManagerModules.workmux
      {
        agents = {
          activity-report = {
            enable = true;
            excludedDirs = [ "/tmp/scratch" ];
          };
          workmux = {
            enable = true;
            settings.worktree_prefix = "wm.v1-";
          };
        };
      }
    ];
  };

  emptyPrefixCfg = mkEval {
    modules = [
      homeManagerModules.activity-report
      homeManagerModules.workmux
      {
        agents = {
          activity-report.enable = true;
          workmux.settings.worktree_prefix = "";
        };
      }
    ];
  };
in
check "home-activity-report" [
  {
    name = "activity-report escapes custom Workmux worktree_prefix and omits regex when prefix is empty";
    ok =
      workmuxCfg.programs.activity-report.settings.excluded_dirs == [
        "/[^/]+__worktrees/wm\\.v1-"
        "/tmp/scratch"
      ]
      && !(emptyPrefixCfg.programs.activity-report.settings ? excluded_dirs);
  }
]
