# ==================================================================================================
# DeepWiki MCP Server Preset
# ==================================================================================================

{
  agentsLib,
}:

{
  config,
  lib,
  ...
}:

let
  p = config.agents.mcp.presets.deepwiki;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.mcp.presets.deepwiki = {
    enable = lib.mkEnableOption "DeepWiki HTTP MCP server preset";
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.mcp.servers = lib.mkIf p.enable {
    deepwiki = {
      displayName = lib.mkDefault agentsLib.mcp.presetDisplayNames.deepwiki;
      type = lib.mkDefault "http";
      url = lib.mkDefault "https://mcp.deepwiki.com/mcp";
    };
  };
}
