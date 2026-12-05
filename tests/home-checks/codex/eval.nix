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
    renamedGptCfg
    desktopEnabledCfg
    desktopDisabledCfg
    invalidDefaultProfileCfg
    missingProviderBaseUrlCfg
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
  # Desktop settings
  # ------------------------------------------------------------------------------------------------
  {
    name = "codex desktop settings and chronicle feature are emitted when enabled and omitted when disabled";
    ok =
      let
        enabledSettings = desktopEnabledCfg.agents.codex.finalSettings;
        disabledSettings = desktopDisabledCfg.agents.codex.finalSettings;
      in
      enabledSettings ? desktop
      && enabledSettings.desktop.codeFontSize == 14
      && enabledSettings.features.chronicle
      && !(disabledSettings ? desktop)
      && !((disabledSettings.features or { }) ? chronicle);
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
    name = "multiple distinct provider caCertFile values fail module assertions";
    ok = throws conflictingCaCertCfg.assertions;
  }
]
