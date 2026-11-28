# ==================================================================================================
# Permission Allows
# ==================================================================================================

{
  lib,
  ownRepositories ? [ ],
}:

{
  commands = import ./commands { inherit lib; };

  mcp = import ./mcp;

  tools = [
    "webFetch"
    "webSearch"
  ];

  paths = [
    "/tmp"
  ];

  policies = import ./policies.nix { inherit lib ownRepositories; };
}
