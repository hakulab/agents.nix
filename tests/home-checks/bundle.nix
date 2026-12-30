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
    stubs
    ;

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
          claude-code.enable = true;
          codex.enable = true;
          agy.enable = true;
          omp.enable = true;
          oxide-code.enable = true;

          acp.enable = true;
          activity-report.enable = true;
          agent-project-move.enable = true;
          ccusage.enable = true;
          ctx7.enable = true;
          t3code.enable = true;
        };
      }
    ];
  };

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
      && !defaultDisabledCfg.agents.workmux.enable
      && !defaultDisabledCfg.agents.agent-memory.enable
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
        oxPkg = combinedCfg.programs.oxide-code.finalPackage;
        statuslineModels = combinedCfg.programs.statusline.settings.models;
        stubOx = stubs.flake-catalog.oxide-code;
      in
      combinedCfg.programs.claude-code.enable
      && combinedCfg.programs.statusline.enable
      && combinedCfg.programs.statusline.package == stubs.flake-catalog.statusline
      && statuslineModels != { }
      && lib.all builtins.isString (builtins.attrValues statuslineModels)
      && combinedCfg.programs.codex.enable
      && combinedCfg.programs.antigravity-cli.enable
      && findPackage "omp" combinedCfg != null
      && combinedCfg.programs.oxide-code.package != stubOx
      && findPackage "ox" combinedCfg == oxPkg
      && lib.count (pkg: pkg == oxPkg || pkg == stubOx) combinedCfg.home.packages == 1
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
      &&
        combinedCfg.programs.activity-report.settings.excluded_dirs == [
          "/[^/]+__worktrees/workmux-"
        ];
  }

  # ------------------------------------------------------------------------------------------------
  # Companion modules (workmux and agent-memory)
  # ------------------------------------------------------------------------------------------------
  {
    name = "workmux auto-enables with any harness and integrates across OMP, Antigravity CLI, and Codex";
    ok =
      let
        agyHooks = combinedCfg.home.file.".gemini/config/hooks.json".source.value;
        codexHooks = combinedCfg.agents.codex.finalSettings.hooks;
      in
      combinedCfg.agents.workmux.enable
      && combinedCfg.home.file ? ".omp/agent/extensions/workmux-status.ts"
      && agyHooks ? workmux
      && hasHookCommand "workmux register-agent" codexHooks.SessionStart
      && hasHookCommand "workmux set-window-status done" codexHooks.Stop;
  }
  {
    name = "agent-memory auto-enables with any harness and wires binary, MCP, skills, and hooks";
    ok =
      let
        dirs = combinedCfg.agents.resolved.configDirs;
        codexHooks = combinedCfg.agents.codex.finalSettings.hooks;
      in
      combinedCfg.agents.agent-memory.enable
      && findPackage "agent-memory" combinedCfg == stubs.flake-catalog.agent-memory
      && lib.elem "agentMemory" combinedCfg.agents.resolved.mcp.enabledServerNames
      && combinedCfg.agents.codex.finalSettings.mcp_servers ? AgentMemory
      && combinedCfg.programs.antigravity-cli.mcpServers ? AgentMemory
      && combinedCfg.home.file.".omp/agent/mcp.json".source.value.mcpServers ? AgentMemory
      && !(combinedCfg.programs.oxide-code.settings ? mcp)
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
      && hasHookCommand "agent-memory hook codex --event session-start" codexHooks.SessionStart
      && hasHookCommand "agent-memory hook codex --event session-end" codexHooks.SessionEnd;
  }
]
