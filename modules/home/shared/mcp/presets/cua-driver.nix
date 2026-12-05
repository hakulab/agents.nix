# ==================================================================================================
# CuaDriver MCP Server Preset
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
  p = config.agents.mcp.presets.cuaDriver;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.mcp.presets.cuaDriver = {
    enable = lib.mkEnableOption "CuaDriver MCP server preset";
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.mcp.servers = lib.mkIf p.enable {
    cuaDriver = {
      displayName = lib.mkDefault agentsLib.mcp.presetDisplayNames.cuaDriver;
      type = lib.mkDefault "stdio";
      command = lib.mkDefault [
        "cua-driver"
        "mcp"
      ];
      setup = lib.mkDefault ''export PATH="''${PATH:+$PATH:}/opt/homebrew/bin:/usr/local/bin"'';
    };
  };
}
