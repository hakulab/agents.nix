# ==================================================================================================
# Default Home Manager Bundle Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness)
    check
    findPackage
    mkEval
    mkStub
    ;

  stubAgentMemory = mkStub "agent-memory";
  stubClaude = mkStub "claude";
  stubOx = mkStub "ox";
  stubStatusline = mkStub "statusline";
  stubWorkmux = mkStub "workmux";

  sharedOnlyCfg = mkEval { modules = [ homeManagerModules.shared ]; };
  defaultDisabledCfg = mkEval { modules = [ homeManagerModules.default ]; };

  deduplicatedCfg = mkEval {
    modules = [
      homeManagerModules.default
      homeManagerModules.shared
      homeManagerModules.codex
      homeManagerModules.workmux
    ];
  };

  combinedCfg = mkEval {
    modules = [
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
          oxide-code = {
            enable = true;
            package = stubOx;
          };

          acp.enable = true;
          activity-report.enable = true;
          agent-memory = {
            enable = true;
            package = stubAgentMemory;
          };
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
  };

  codexOnlyCfg = mkEval {
    modules = [
      homeManagerModules.default
      {
        agents.codex.enable = true;
      }
    ];
  };

  hasHookCommand =
    command: entries:
    lib.any (entry: lib.any (hook: (hook.command or "") == command) (entry.hooks or [ ])) entries;

  hasHookSuffix =
    suffix: entries:
    lib.any (
      entry: lib.any (hook: lib.hasSuffix suffix (hook.command or "")) (entry.hooks or [ ])
    ) entries;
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
      && !(defaultDisabledCfg.xdg.configFile ? "ox/config.toml");
  }
  {
    name = "importing homeManagerModules.default alongside individual modules deduplicates cleanly";
    ok = !deduplicatedCfg.agents.codex.enable;
  }

  # ------------------------------------------------------------------------------------------------
  # Combined bundle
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
      && findPackage "omp" combinedCfg != null
      && findPackage "ox" combinedCfg == stubOx
      && combinedCfg.xdg.configFile ? "ox/config.toml"
      && combinedCfg.programs.activity-report.enable
      && combinedCfg.programs.agent-project-move.enable
      && combinedCfg.xdg.configFile ? "claude/ccusage.json"
      && combinedCfg.xdg.configFile ? "workmux/config.yaml"
      && combinedCfg.agents.acp.claudeAdapter.executable != null
      && combinedCfg.agents.acp.codexAdapter.executable != null
      && combinedCfg.agents.acp.agyAdapter.enable
      && combinedCfg.agents.acp.oxideCodeAdapter.enable
      && lib.count (pkg: pkg == agyPkg) combinedCfg.home.packages == 1
      && lib.count (pkg: pkg == stubOx) combinedCfg.home.packages == 1
      &&
        combinedCfg.programs.activity-report.settings.excluded_dirs == [
          "/[^/]+__worktrees/workmux-"
        ];
  }

  # ------------------------------------------------------------------------------------------------
  # Workmux integration
  # ------------------------------------------------------------------------------------------------
  {
    name = "workmux integrates with Claude Code, OMP, and Antigravity CLI when enabled together";
    ok =
      let
        agyHooks = combinedCfg.home.file.".gemini/config/hooks.json".source.value;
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
      && !(codexOnlyCfg.agents.codex.finalSettings.hooks ? Stop);
  }

  # ------------------------------------------------------------------------------------------------
  # Agent memory integration
  # ------------------------------------------------------------------------------------------------
  {
    name = "agent-memory wires binary, MCP preset (excluding ox), bundled skills, and hooks across harnesses";
    ok =
      let
        dirs = combinedCfg.agents.resolved.configDirs;
        codexHooks = combinedCfg.agents.codex.finalSettings.hooks;
      in
      findPackage "agent-memory" combinedCfg == stubAgentMemory
      && lib.elem "agentMemory" combinedCfg.agents.resolved.mcp.enabledServerNames
      && combinedCfg.agents.codex.finalSettings.mcp_servers ? AgentMemory
      && combinedCfg.programs.antigravity-cli.mcpServers ? AgentMemory
      && combinedCfg.home.file.".omp/agent/mcp.json".source.value.mcpServers ? AgentMemory
      && !(combinedCfg.xdg.configFile ? "ox/mcp.toml")
      && combinedCfg.home.file ? "${dirs.claude}/skills/memory-dream"
      && combinedCfg.home.file ? "${dirs.claude}/skills/memory-migrate"
      && combinedCfg.home.file ? "${dirs.codex}/skills/memory-dream"
      && combinedCfg.home.file ? "${dirs.codex}/skills/memory-migrate"
      && combinedCfg.home.file ? "${dirs.omp}/skills/memory-dream"
      && combinedCfg.home.file ? "${dirs.omp}/skills/memory-migrate"
      && combinedCfg.home.file ? "${dirs.agy}/skills/memory-dream"
      && combinedCfg.home.file ? "${dirs.agy}/skills/memory-migrate"
      && combinedCfg.xdg.configFile ? "ox/skills/memory-dream"
      && combinedCfg.xdg.configFile ? "ox/skills/memory-migrate"
      && combinedCfg.home.file ? ".omp/agent/extensions/agent-memory.ts"
      && hasHookSuffix "hook codex --event session-start" codexHooks.SessionStart
      && hasHookSuffix "hook codex --event session-end" codexHooks.SessionEnd;
  }
  {
    name = "codex without agent-memory enabled does not receive agent-memory hooks";
    ok =
      !(codexOnlyCfg.agents.codex.finalSettings.hooks ? SessionEnd)
      && !(hasHookSuffix "hook codex --event session-start" (
        codexOnlyCfg.agents.codex.finalSettings.hooks.SessionStart or [ ]
      ));
  }
]
