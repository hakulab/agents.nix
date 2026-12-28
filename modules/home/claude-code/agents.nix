# ==================================================================================================
# Claude Code Custom Agents
# ==================================================================================================

{
  lib,
  resolved,
  profile,
  enabledAgents,
}:

let
  inherit (profile) agentModels efforts;

  renderField =
    settings: field: lib.optional (settings ? ${field}) "${field}: ${toString settings.${field}}";

  renderFrontmatter =
    name: agent:
    let
      settings =
        agent.claude
        // {
          model = agentModels.${agent.workload};
        }
        // lib.optionalAttrs (efforts ? ${agent.workload}) {
          effort = efforts.${agent.workload};
        };

      skills = settings.skills or agent.skills;
      tools = settings.tools or [ ];

      frontmatterLines = [
        "name: ${name}"
        "description: ${builtins.toJSON agent.description}"
      ]
      ++ lib.concatMap (renderField settings) [
        "color"
        "model"
        "effort"
        "permissionMode"
        "maxTurns"
        "memory"
        "isolation"
      ]
      ++ lib.optional (settings ? background) "background: ${lib.boolToString settings.background}"
      ++ lib.optionals (skills != [ ]) ([ "skills:" ] ++ map (skill: "  - ${skill}") skills)
      ++ lib.optional (tools != [ ]) "tools: ${lib.concatStringsSep ", " tools}";
    in
    lib.concatStringsSep "\n" ([ "---" ] ++ frontmatterLines ++ [ "---" ]);

  renderAgent = name: agent: ''
    ${renderFrontmatter name agent}

    ${agent.prompt}
  '';

  allAgents = lib.mapAttrs renderAgent resolved.agentRoles;
in
{
  files = lib.filterAttrs (name: _: lib.elem name enabledAgents) allAgents;
}
