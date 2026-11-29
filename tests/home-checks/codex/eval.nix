# ==================================================================================================
# Codex Home Manager Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  fixtures,
}:

let
  inherit (harness) check throws;

  inherit (fixtures)
    fullCfg
    noResearcherCfg
    renamedGptCfg
    filteredProfilesCfg
    invalidDefaultProfileCfg
    missingProviderBaseUrlCfg
    missingMcpServerCfg
    conflictingCaCertCfg
    mkModelCatalog
    readProfile
    ;

  fullSettings = fullCfg.agents.codex.finalSettings;
in
check "home-codex" [
  # ------------------------------------------------------------------------------------------------
  # Profiles and model catalogs
  # ------------------------------------------------------------------------------------------------
  {
    name = "custom providers and profiles emit model catalogs while excluding other-client profiles";
    ok =
      let
        stateDir = "${fullCfg.xdg.stateHome}/codex";
        gwGptProfile = readProfile fullCfg stateDir "gw-gpt";
        gwLocalProfile = readProfile fullCfg stateDir "gw-local";
      in
      fullSettings.model_providers.my-gateway.base_url == "https://gw.example.test/openai/v1"
      && fullSettings.model_providers.my-gateway.auth.args == [ "/run/secrets/gw-codex" ]
      && !(fullCfg.home.file ? "${stateDir}/profiles/claude-only.config.toml")
      && gwGptProfile.model == "openai/gpt-6.2-sol"
      && gwGptProfile ? model_catalog_json
      && gwGptProfile ? model_auto_compact_token_limit
      && gwLocalProfile.model == "local/coder"
      && gwLocalProfile ? model_catalog_json
      && !(gwLocalProfile ? model_auto_compact_token_limit)
      && lib.all (a: a.assertion) fullCfg.assertions;
  }
  {
    name = "auth.enabledProfiles allowlist filters installed Codex profiles and model_providers";
    ok =
      let
        stateDir = "${filteredProfilesCfg.xdg.stateHome}/codex";
      in
      builtins.attrNames filteredProfilesCfg.agents.resolved.clientProfiles.codex == [ "official" ]
      && filteredProfilesCfg.home.file ? "${stateDir}/profiles/official.config.toml"
      && !(filteredProfilesCfg.home.file ? "${stateDir}/profiles/gw-gpt.config.toml")
      && !(filteredProfilesCfg.agents.codex.finalSettings ? model_providers)
      && lib.all (a: a.assertion) filteredProfilesCfg.assertions;
  }
  {
    name = "slugPrefix falls back to empty when default modelId does not end with modelKey";
    ok =
      let
        resolvedProfiles = renamedGptCfg.agents.resolved.resolveProfiles {
          nativeFamily = "gpt";
          client = "codex";
        };
        catalog = mkModelCatalog renamedGptCfg resolvedProfiles.renamed;
      in
      lib.hasInfix "--arg prefix ''" catalog.buildCommand
      && !(lib.hasInfix "--arg prefix 'custom/renamed-gpt'" catalog.buildCommand);
  }
  {
    name = "custom model catalog includes distinct prose workload model";
    ok =
      let
        resolvedProfiles = fullCfg.agents.resolved.resolveProfiles {
          nativeFamily = "gpt";
          client = "codex";
        };
        catalog = mkModelCatalog fullCfg resolvedProfiles.gw-local;
        slugs = map (model: model.slug) (builtins.fromJSON catalog.modelMetadata).models;
      in
      lib.elem "local/coder" slugs && lib.elem "local/writer" slugs;
  }
  {
    name = "explorer override is omitted when researcher agent is disabled";
    ok =
      let
        stateDir = "${noResearcherCfg.xdg.stateHome}/codex";
        officialProfile = readProfile noResearcherCfg stateDir "official";
      in
      officialProfile.agents ? implementer
      && !(officialProfile.agents ? researcher)
      && !(officialProfile.agents ? explorer);
  }

  # ------------------------------------------------------------------------------------------------
  # MCP
  # ------------------------------------------------------------------------------------------------
  {
    name = "Codex reviewer policy describes only MCP gates for selected servers";
    ok =
      fullSettings.mcp_servers ? CustomHttp
      && !(fullSettings.mcp_servers ? Blocked)
      && lib.hasInfix "`delete_item` on the CustomHttp MCP server" fullSettings.auto_review.extra_policy
      && !(lib.hasInfix "`edit_item` on the CustomHttp MCP server" fullSettings.auto_review.extra_policy);
  }

  # ------------------------------------------------------------------------------------------------
  # Assertions
  # ------------------------------------------------------------------------------------------------
  {
    name = "invalid auth.defaultProfile fails module assertions";
    ok = throws invalidDefaultProfileCfg.assertions;
  }
  {
    name = "referenced provider without baseUrl or openai-responses URL fails module assertions";
    ok = throws missingProviderBaseUrlCfg.assertions;
  }
  {
    name = "enabledServers referencing an unavailable MCP server fails settings evaluation";
    ok = throws missingMcpServerCfg.agents.codex.finalSettings.mcp_servers;
  }
  {
    name = "multiple distinct provider caCertFile values fail module assertions";
    ok = throws conflictingCaCertCfg.assertions;
  }
]
