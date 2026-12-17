# ==================================================================================================
# Antigravity CLI Custom Agents
# ==================================================================================================

{
  lib,
  resolved,
  enabledAgents,
}:

let
  inherit (import ./models.nix { inherit lib resolved; }) tierFor;

  defaultTools = [
    "read_file"
    "edit_file"
    "write_file"
    "run_command"
    "manage_task"
    "search_web"
  ];

  renderFrontmatter =
    name: agent:
    let
      isMainAgent = agent.agy.mainAgent or false;
      isSubagent = agent.agy.subagent or (!isMainAgent);

      settings = {
        tools = defaultTools;
      }
      // removeAttrs agent.agy [
        "name"
        "description"
        "mainAgent"
        "subagent"
        "model"
      ];

      frontmatterLines = [
        "name: ${builtins.toJSON name}"
        "description: ${builtins.toJSON agent.description}"
        "mainAgent: ${lib.boolToString isMainAgent}"
        "subagent: ${lib.boolToString isSubagent}"
        "model: ${tierFor agent.workload}"
      ]
      ++ lib.mapAttrsToList (field: value: "${field}: ${builtins.toJSON value}") settings;
    in
    lib.concatStringsSep "\n" ([ "---" ] ++ frontmatterLines ++ [ "---" ]);

  renderAgent = name: agent: ''
    ${renderFrontmatter name agent}

    ${agent.prompt}
  '';
in
{
  homeFiles = lib.mapAttrs' (
    name: agent:
    lib.nameValuePair "${resolved.configDirs.agy}/agents/${name}.md" {
      text = renderAgent name agent;
    }
  ) (lib.filterAttrs (name: _: lib.elem name enabledAgents) resolved.agentRoles);
}
