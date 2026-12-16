# ==================================================================================================
# AgentMemory MCP Server Preset
# ==================================================================================================

{
  flake-catalog,
  agentsLib,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  p = config.agents.mcp.presets.agentMemory;
  system = pkgs.stdenv.hostPlatform.system;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.mcp.presets.agentMemory = {
    enable = lib.mkEnableOption "AgentMemory MCP server preset";
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.mcp.servers = lib.mkIf p.enable {
    agentMemory = {
      displayName = lib.mkDefault agentsLib.mcp.presetDisplayNames.agentMemory;
      type = lib.mkDefault "stdio";
      command = lib.mkDefault [
        (lib.getExe flake-catalog.packages.${system}.agent-memory)
        "serve"
        "--mcp"
      ];
    };
  };
}
