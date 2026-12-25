# ==================================================================================================
# Oxide Code MCP Configuration
# ==================================================================================================

{
  lib,
  resolved,
  enabledServers,
}:

let
  startupTimeoutMs = resolved.mcp.timeouts.startup * 1000;

  mkEntry =
    name:
    let
      displayName = resolved.mcp.displayNames.${name};
      server = resolved.mcp.servers.${name};
      invalidName =
        displayName == ""
        || lib.hasInfix "__" displayName
        || lib.hasInfix ":" displayName
        || lib.hasSuffix "_" displayName;
    in
    if invalidName then
      throw "oxide-code: MCP display name `${displayName}` cannot be empty, contain `__` or `:`, or end with `_`"
    else if server.type == "stdio" then
      lib.nameValuePair displayName {
        inherit (server) command;
      }
    else if server.type == "http" then
      lib.nameValuePair displayName {
        inherit (server) url;
      }
    else
      throw "oxide-code: unsupported MCP server type `${server.type}` for `${name}`";

  serversConfig = builtins.listToAttrs (map mkEntry enabledServers);

  mcpConfig = lib.optionalAttrs (serversConfig != { }) {
    startup_timeout_ms = startupTimeoutMs;
    servers = serversConfig;
  };
in
{
  inherit mcpConfig;
}
