# ==================================================================================================
# Default Home Manager Bundle Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness) check evalModules mkStub;

  stubClaude = mkStub "claude";
  stubStatusline = mkStub "statusline";
  stubWorkmux = mkStub "workmux";

  sharedOnlyCfg = evalModules [ homeManagerModules.shared ];
  defaultDisabledCfg = evalModules [ homeManagerModules.default ];

  deduplicatedCfg = evalModules [
    homeManagerModules.default
    homeManagerModules.shared
    homeManagerModules.codex
    homeManagerModules.workmux
  ];

  combinedCfg = evalModules [
    homeManagerModules.default
    {
      agents = {
        claude-code = {
          enable = true;
          package = stubClaude;
          statusline.package = stubStatusline;
        };

        codex.enable = true;
        agy.enable = true;
        omp.enable = true;

        acp.enable = true;
        activity-report.enable = true;
        agent-project-move.enable = true;
        ccusage.enable = true;
        ctx7.enable = true;
        t3code.enable = true;

        workmux = {
          enable = true;
          package = stubWorkmux;
        };
      };
    }
  ];

  codexOnlyCfg = evalModules [
    homeManagerModules.default
    {
      agents.codex.enable = true;
    }
  ];

  hasHookCommand =
    command: entries:
    lib.any (entry: lib.any (hook: (hook.command or "") == command) (entry.hooks or [ ])) entries;
in
check "home-default" [
  # ------------------------------------------------------------------------------------------------
  # Default disabled state
  # ------------------------------------------------------------------------------------------------
  {
    name = "homeManagerModules.default adds no packages or config files when nothing is enabled";
    ok =
      defaultDisabledCfg.home.packages == sharedOnlyCfg.home.packages
      && !(defaultDisabledCfg.xdg.configFile ? "workmux/config.yaml")
      && !(defaultDisabledCfg.xdg.configFile ? "claude/ccusage.json")
      && lib.all (a: a.assertion) defaultDisabledCfg.assertions;
  }
  {
    name = "importing homeManagerModules.default alongside individual modules deduplicates cleanly";
    ok = !deduplicatedCfg.agents.codex.enable && lib.all (a: a.assertion) deduplicatedCfg.assertions;
  }

  # ------------------------------------------------------------------------------------------------
  # Combined multi-assistant and tool evaluation
  # ------------------------------------------------------------------------------------------------
  {
    name = "enabling all assistants and tools together evaluates cleanly without conflicts";
    ok =
      let
        agyPkg = combinedCfg.programs.antigravity-cli.package;
        statuslineModels = combinedCfg.programs.statusline.settings.models;
      in
      combinedCfg.programs.claude-code.enable
      && combinedCfg.programs.statusline.enable
      && combinedCfg.programs.statusline.package == stubStatusline
      && statuslineModels != { }
      && lib.all builtins.isString (builtins.attrValues statuslineModels)
      && combinedCfg.programs.codex.enable
      && combinedCfg.programs.antigravity-cli.enable
      && lib.any (pkg: (pkg.meta.mainProgram or pkg.name) == "omp") combinedCfg.home.packages
      && combinedCfg.programs.activity-report.enable
      && combinedCfg.programs.agent-project-move.enable
      && combinedCfg.xdg.configFile ? "claude/ccusage.json"
      && combinedCfg.xdg.configFile ? "workmux/config.yaml"
      && combinedCfg.agents.acp.claudeAdapter.executable != null
      && combinedCfg.agents.acp.codexAdapter.executable != null
      && combinedCfg.agents.acp.agyAdapter.enable
      && lib.count (pkg: pkg == agyPkg) combinedCfg.home.packages == 1
      &&
        combinedCfg.programs.activity-report.settings.excluded_dirs == [
          "/[^/]+__worktrees/workmux-"
        ]
      && lib.all (a: a.assertion) combinedCfg.assertions;
  }

  # ------------------------------------------------------------------------------------------------
  # Workmux integration
  # ------------------------------------------------------------------------------------------------
  {
    name = "workmux integrates with Claude Code, OMP, and Antigravity CLI when enabled together";
    ok =
      let
        hooksSource = combinedCfg.home.file.".gemini/config/hooks.json".source.value;
        agyHooks = builtins.fromJSON (builtins.unsafeDiscardStringContext hooksSource);
      in
      combinedCfg.home.file ? ".omp/agent/extensions/workmux-status.ts" && agyHooks ? workmux;
  }
  {
    name = "workmux installs Codex status hooks by default when both modules are enabled";
    ok =
      let
        codexHooks = combinedCfg.agents.codex.finalSettings.hooks;
      in
      hasHookCommand "workmux register-agent" codexHooks.SessionStart
      && hasHookCommand "workmux set-window-status done" codexHooks.Stop;
  }
  {
    name = "codex without workmux enabled does not receive Workmux status hooks";
    ok =
      !codexOnlyCfg.agents.workmux.enable
      && !(hasHookCommand "workmux register-agent" (
        codexOnlyCfg.agents.codex.finalSettings.hooks.SessionStart or [ ]
      ))
      && !(codexOnlyCfg.agents.codex.finalSettings.hooks ? Stop)
      && lib.all (a: a.assertion) codexOnlyCfg.assertions;
  }
]
