# ==================================================================================================
# Antigravity CLI Permissions
# ==================================================================================================

{
  config,
  lib,
  agentsLib,
  enabledServers,
}:

let
  inherit (config.agents)
    instructions
    providers
    resolved
    ;

  policy = resolved.permissions;
  instructionsDir = "${config.xdg.dataHome}/agents-nix/instructions";

  toCommand = command: "command(${command})";
  toMcp = entry: "mcp(${resolved.mcp.displayNames.${entry.server}}/${entry.tool})";
  forEnabledServers = lib.filter (entry: lib.elem entry.server enabledServers);

  skillRules = map toCommand (resolved.mkSkillScriptPaths "${resolved.configDirs.agy}/skills");

  pathRules = lib.concatMap (path: [
    "read_file(${path})"
    "write_file(${path})"
  ]) policy.allows.paths;

  profileKeyFile =
    profile:
    if profile.provider == null then
      null
    else
      agentsLib.profiles.apiKeyFileFor providers.${profile.provider} "agy";

  keyFiles = lib.unique (
    lib.filter (file: file != null) (
      map profileKeyFile (builtins.attrValues resolved.clientProfiles.agy)
    )
  );
in
{
  agentMode = "auto";
  allowNonWorkspaceAccess = true;
  artifactReviewPolicy = "always-proceed";
  enableTerminalSandbox = false;
  toolPermission = "always-proceed";

  permissions = {
    allow =
      map toCommand policy.allowCommands
      ++ skillRules
      ++ map toMcp (forEnabledServers policy.mcpAllows)
      ++ pathRules
      ++ lib.optional instructions.enable "read_file(${instructionsDir})"
      ++ map (path: "read_file(${path})") resolved.projectedSkillSources;

    ask = [ ];

    deny =
      map (path: "read_file(${path})") keyFiles
      ++ lib.optional instructions.enable "write_file(${instructionsDir})";
  };
}
