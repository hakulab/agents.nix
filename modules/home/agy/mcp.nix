# ==================================================================================================
# Antigravity CLI MCP Configuration
# ==================================================================================================

{
  lib,
  resolved,
  enabledServers,
}:

{
  serversConfig = builtins.listToAttrs (
    map (
      name:
      lib.nameValuePair resolved.mcp.displayNames.${name} (
        builtins.intersectAttrs {
          command = null;
          url = null;
        } resolved.mcp.servers.${name}
      )
    ) enabledServers
  );
}
