# ==================================================================================================
# OMP Home Manager Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  fixtures,
}:

let
  inherit (harness) check throws;

  inherit (fixtures)
    findPackageNamed
    combinedCfg
    filteredProfilesCfg
    longMcpToolCfg
    namespaceCfg
    invalidDefaultCfg
    conflictingCaCfg
    missingMcpServerCfg
    missingBaseUrlCfg
    mcpConfig
    ;
in
check "home-omp" [
  # ------------------------------------------------------------------------------------------------
  # MCP
  # ------------------------------------------------------------------------------------------------
  {
    name = "permissions guard throws on MCP tool names exceeding 64 characters";
    ok = throws (findPackageNamed "omp" (longMcpToolCfg { }).home.packages).buildCommand;
  }
  {
    name = "permissions ignore MCP tools on servers disabled for OMP";
    ok =
      let
        cfg = longMcpToolCfg { disabledServers = [ "github" ]; };
        pkg = findPackageNamed "omp" cfg.home.packages;
      in
      !(throws pkg.buildCommand);
  }
  {
    name = "OMP rejects selected servers that normalize to the same namespace";
    ok =
      throws (mcpConfig (namespaceCfg "Team-API" "team_api" [ ]))
      && throws (mcpConfig (namespaceCfg "---" "Server" [ ]))
      && throws (mcpConfig (namespaceCfg "Key" "Key" [ ]));
  }
  {
    name = "disabling an OMP alias leaves the selected server in the generated MCP config";
    ok =
      (mcpConfig (namespaceCfg "Team-API" "team_api" [ "secondary" ])).mcpServers == {
        "Team-API" = {
          type = "http";
          timeout = 120000;
          url = "https://primary.example.test/mcp";
        };
      };
  }

  # ------------------------------------------------------------------------------------------------
  # Profiles
  # ------------------------------------------------------------------------------------------------
  {
    name = "generated profile YAML resolves model roles, aliases, and compaction thresholds";
    ok =
      let
        stateDir = "${combinedCfg.xdg.stateHome}/omp";
        profile =
          builtins.fromJSON
            combinedCfg.home.file."${stateDir}/profiles/work-claude.config.yml".source.value;
      in
      profile.modelRoles.flagship == "my-gateway-anthropic/gw/claude-opus-5-5:high"
      && profile.modelRoles.prose == "my-gateway-google/google/gemini-4-neon:high"
      && profile.modelRoles.plan == "@flagship"
      && profile.compaction.enabled
      && profile.compaction.modelThresholds."my-gateway-anthropic/gw/claude-opus-5-5" == 400000
      && lib.all (a: a.assertion) combinedCfg.assertions;
  }
  {
    name = "ompModelsYaml activation installs generated models.yml with 0600 mode";
    ok =
      let
        activation = combinedCfg.home.activation.ompModelsYaml.data;
        modelsPath = lib.escapeShellArg "${combinedCfg.home.homeDirectory}/.omp/agent/models.yml";
      in
      lib.hasInfix "install -m0600" activation && lib.hasInfix modelsPath activation;
  }
  {
    name = "auth.enabledProfiles allowlist filters installed profile files";
    ok =
      let
        stateDir = "${filteredProfilesCfg.xdg.stateHome}/omp";
      in
      builtins.attrNames filteredProfilesCfg.agents.resolved.clientProfiles.omp == [ "official" ]
      && filteredProfilesCfg.home.file ? "${stateDir}/profiles/official.config.yml"
      && !(filteredProfilesCfg.home.file ? "${stateDir}/profiles/gw-gpt.config.yml")
      && lib.all (a: a.assertion) filteredProfilesCfg.assertions;
  }

  # ------------------------------------------------------------------------------------------------
  # Assertions
  # ------------------------------------------------------------------------------------------------
  {
    name = "unknown MCP server in enabledServers fails settings evaluation";
    ok = throws (mcpConfig missingMcpServerCfg);
  }
  {
    name = "invalid auth.defaultProfile fails module assertion";
    ok = throws invalidDefaultCfg.assertions;
  }
  {
    name = "multiple distinct provider caCertFile paths fail module assertion";
    ok = throws conflictingCaCfg.assertions;
  }
  {
    name = "provider without baseUrl or matching apiUrls throws when generating models.yml";
    ok = throws missingBaseUrlCfg.home.activation.ompModelsYaml.data;
  }
]
