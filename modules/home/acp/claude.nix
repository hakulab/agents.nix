# ==================================================================================================
# Claude Code ACP Adapter (agents.acp.claudeAdapter)
# ==================================================================================================

{
  config,
  lib,
  llmAgentsPackages,
  profileBin,
  programExecutable,
  mkAdapter,
}:

let
  adapterCfg = config.agents.acp.claudeAdapter;
  defaultExecutable = programExecutable "claude" (config.programs.claude-code or { });

  package = mkAdapter {
    pkg = adapterCfg.package;
    bin = "claude-agent-acp";
    executableVar = "CLAUDE_CODE_EXECUTABLE";
    inherit (adapterCfg) executable;
  };
in
{
  options = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install and register the claude-agent-acp adapter";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = llmAgentsPackages.claude-agent-acp;
      description = "Package providing the claude-agent-acp binary";
    };

    executable = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = defaultExecutable;
      description = "Path exported as CLAUDE_CODE_EXECUTABLE for claude-agent-acp";
    };
  };

  packages = lib.optional adapterCfg.enable package;

  agents = lib.optionalAttrs adapterCfg.enable {
    claude.argv = [ (profileBin "claude-agent-acp") ];
  };
}
