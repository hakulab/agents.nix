# ==================================================================================================
# Oxide Code Subagent Profiles
# ==================================================================================================

{
  lib,
  resolved,
  profileName,
  profile,
  validEfforts,
}:

let
  resolveRoleModel =
    agent:
    let
      isCustomWorkload = agent.workload != "default" && profile.workloads ? ${agent.workload};
      modelKey = if isCustomWorkload then "${profileName}/${agent.workload}" else profileName;
      workload = if isCustomWorkload then profile.workloads.${agent.workload} else profile.roles.default;
      effort =
        if workload.effort != null && lib.elem workload.effort validEfforts then workload.effort else null;
    in
    {
      inherit modelKey effort;
    };

  renderFrontmatter =
    name: agent:
    let
      inherit (resolveRoleModel agent) modelKey effort;
      oxRole = agent.oxide-code or { };
      tools = oxRole.tools or [ ];
      skills = oxRole.skills or agent.skills;
      maxTurns = oxRole.maxTurns or null;

      frontmatterLines = [
        "name: ${builtins.toJSON name}"
        "description: ${builtins.toJSON agent.description}"
        "model: ${builtins.toJSON modelKey}"
      ]
      ++ lib.optional (effort != null) "reasoning_effort: ${builtins.toJSON effort}"
      ++ lib.optional (oxRole.readOnly or false) "read_only: true"
      ++ lib.optional (tools != [ ]) "tools: ${lib.concatStringsSep ", " tools}"
      ++ lib.optional (skills != [ ]) "skills: ${lib.concatStringsSep ", " skills}"
      ++ lib.optional (maxTurns != null) "max_turns: ${toString maxTurns}";
    in
    lib.concatStringsSep "\n" ([ "---" ] ++ frontmatterLines ++ [ "---" ]);

  renderAgent = name: agent: ''
    ${renderFrontmatter name agent}

    ${agent.prompt}
  '';
in
{
  files = lib.mapAttrs renderAgent resolved.agentRoles;
}
