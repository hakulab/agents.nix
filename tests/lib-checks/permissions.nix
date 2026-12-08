# ==================================================================================================
# Permissions Policy Checks
# ==================================================================================================

{
  lib,
  agentsLib,
  harness,
}:

let
  inherit (harness) check throws;

  defaultPolicy = agentsLib.permissions.defaultPolicy;

  customPolicy = agentsLib.permissions.mkPolicy {
    ownRepositories = [ "github.com/example" ];
    extraServerDisplayNames.custom = "Custom";
    extraAllowCommands.readOnly = [ "example-status" ];
    extraGateCommands = [
      {
        command = "example-deploy";
        reason = "Deploys production services.";
      }
    ];
    extraMcpAllows.custom = [ "read_item" ];
    extraMcpGates.custom = [
      {
        tool = "delete_item";
        reason = "Deletes remote items.";
      }
    ];
  };

  invalidPolicyCases = [
    {
      name = "rejects allow overlapping gate";
      args.extraAllowCommands.readOnly = [ "sudo ls" ];
    }
    {
      name = "rejects readOnly covering mutating";
      args.extraAllowCommands.mutating = [ "ls -la" ];
    }
    {
      name = "rejects duplicate command";
      args.extraAllowCommands.readOnly = [ "ls" ];
    }
    {
      name = "rejects wildcard command";
      args.extraAllowCommands.readOnly = [ "git *" ];
    }
    {
      name = "rejects unknown MCP server";
      args.extraMcpAllows.unknownServer = [ "list_things" ];
    }
    {
      name = "rejects MCP tool both allowed and gated";
      args.extraMcpAllows.github = [ "merge_pull_request" ];
    }
  ];
in
check "lib-permissions" (
  [
    {
      name = "default policy evaluates cleanly";
      ok =
        defaultPolicy.ownRepositories == [ ]
        && builtins.length defaultPolicy.allowCommands > 0
        && builtins.length defaultPolicy.gateCommands > 0
        && builtins.length defaultPolicy.mcpAllows > 0
        && builtins.length defaultPolicy.mcpGates > 0;
    }
    {
      name = "default policy exposes commands by domain";
      ok =
        builtins.length (builtins.attrNames defaultPolicy.allows.commands.byDomain) > 0
        && lib.all (
          cmd: lib.elem cmd defaultPolicy.allowCommands
        ) defaultPolicy.allows.commands.byDomain.forge.readOnly;
    }
    {
      name = "custom policy extends commands and MCP servers";
      ok =
        customPolicy.ownRepositories == [ "github.com/example" ]
        && lib.elem "example-status" customPolicy.allowCommands
        && lib.elem "example-deploy" customPolicy.gateCommands
        && lib.any (
          entry: entry.server == "custom" && entry.displayName == "Custom" && entry.tool == "read_item"
        ) customPolicy.mcpAllows
        && lib.any (entry: entry.server == "custom" && entry.tool == "delete_item") customPolicy.mcpGates;
    }
  ]
  ++ map (case: {
    inherit (case) name;
    ok = throws (agentsLib.permissions.mkPolicy case.args);
  }) invalidPolicyCases
)
