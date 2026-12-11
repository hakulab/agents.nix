# ==================================================================================================
# Oxide Code MCP Configuration
# ==================================================================================================

{
  lib,
  resolved,
  deferTools,
  disabledServers,
}:

let
  selectedServers = lib.subtractLists disabledServers resolved.mcp.enabledServerNames;
  timeoutMs = resolved.mcp.timeouts.startup * 1000;

  # Omit CA cert and secret-file fields here because ox-plugin-mcp does not support them for HTTP
  # servers yet (hakulab/oxide-code#1438).
  mkEntry =
    name:
    let
      displayName = resolved.mcp.displayNames.${name};
      server = resolved.mcp.servers.${name};
      invalidName = displayName == "" || lib.hasInfix "__" displayName || lib.hasInfix ":" displayName;
    in
    if invalidName then
      throw "oxide-code: MCP display name `${displayName}` cannot be empty or contain `__` or `:`"
    else if server.type == "stdio" then
      lib.nameValuePair displayName {
        inherit (server) command;
        timeout_ms = timeoutMs;
      }
    else if server.type == "http" then
      lib.nameValuePair displayName {
        inherit (server) url;
        timeout_ms = timeoutMs;
      }
    else
      throw "oxide-code: unsupported MCP server type `${server.type}` for `${name}`";

  serversConfig = builtins.listToAttrs (map mkEntry selectedServers);

  mcpConfig = {
    defer_tools = deferTools;
  }
  // lib.optionalAttrs (serversConfig != { }) {
    servers = serversConfig;
  };
in
{
  inherit mcpConfig serversConfig;
}
