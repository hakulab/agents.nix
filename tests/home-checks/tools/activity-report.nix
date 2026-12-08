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

  standaloneCfg = mkEval {
    modules = [
      homeManagerModules.activity-report
      {
        agents.activity-report.enable = true;
      }
    ];
  };
in
check "home-activity-report" [
  {
    name = "activity-report escapes custom Workmux worktree_prefix and omits regex when workmux is disabled";
    ok =
      workmuxCfg.programs.activity-report.settings.excluded_dirs == [
        "/[^/]+__worktrees/wm\\.v1-"
        "/tmp/scratch"
      ]
      && !(standaloneCfg.programs.activity-report.settings ? excluded_dirs);
  }
]
