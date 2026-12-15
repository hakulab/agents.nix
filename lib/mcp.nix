# ==================================================================================================
# MCP Server Options
# ==================================================================================================

{
  lib,
}:

let
  presetDisplayNames = {
    agentMemory = "AgentMemory";
    atlassian = "Atlassian";
    chromeDevtools = "ChromeDevTools";
    cuaDriver = "CuaDriver";
    deepwiki = "DeepWiki";
    exa = "Exa";
    github = "GitHub";
    gitlab = "GitLab";
    scrapling = "Scrapling";
  };

  presetServerNames = builtins.attrNames presetDisplayNames;

  mkEnabledServersOption =
    {
      default ? [ ],
      description,
    }:
    lib.mkOption {
      type = lib.types.listOf lib.types.str;
      inherit default description;
    };

  mkDisabledServersOption =
    { description }:
    lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      inherit description;
    };

  mkMcpOptions =
    {
      default ? [ ],
      description ? "MCP servers",
    }:
    {
      enabledServers = mkEnabledServersOption {
        inherit default;
        description = "${description} to enable";
      };

      disabledServers = mkDisabledServersOption {
        description = "${description} to disable";
      };
    };

  computeEnabledServers = cfg: lib.subtractLists cfg.disabledServers cfg.enabledServers;
in
{
  inherit
    presetDisplayNames
    presetServerNames
    mkEnabledServersOption
    mkDisabledServersOption
    mkMcpOptions
    computeEnabledServers
    ;
}
