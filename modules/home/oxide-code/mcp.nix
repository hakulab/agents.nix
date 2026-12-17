# ==================================================================================================
# Oxide Code MCP Configuration
# ==================================================================================================

{
  lib,
  resolved,
  enabledServers,
}:

let
  timeoutMs = resolved.mcp.timeouts.startup * 1000;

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
      lib.nameValuePair displayName (
        {
          inherit (server) url;
          timeout_ms = timeoutMs;
        }
        // lib.optionalAttrs ((server.headers or { }) != { }) {
          inherit (server) headers;
        }
        // lib.optionalAttrs ((server.headerFiles or { }) != { }) {
          header_files = server.headerFiles;
        }
        // lib.optionalAttrs ((server.bearerTokenFile or null) != null) {
          bearer_token_file = server.bearerTokenFile;
        }
        // lib.optionalAttrs ((server.authCommand or [ ]) != [ ]) {
          auth_command = server.authCommand;
        }
        // lib.optionalAttrs ((server.extraCaCerts or [ ]) != [ ]) {
          extra_ca_certs = server.extraCaCerts;
        }
        // lib.optionalAttrs (server.noProxy or false) {
          no_proxy = true;
        }
        // lib.optionalAttrs ((server.startupTimeout or null) != null) {
          startup_timeout_ms = server.startupTimeout * 1000;
        }
      )
    else
      throw "oxide-code: unsupported MCP server type `${server.type}` for `${name}`";

  serversConfig = builtins.listToAttrs (map mkEntry enabledServers);

  mcpConfig = {
    defer_tools = true;
  }
  // lib.optionalAttrs (serversConfig != { }) {
    servers = serversConfig;
  };
in
{
  inherit mcpConfig serversConfig;
}
