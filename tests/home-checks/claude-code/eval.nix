# ==================================================================================================
# Claude Code Home Manager Evaluation Checks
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
    minimalHooksAndNoStatuslineCfg
    edgeCasesCfg
    missingBaseUrlProfileCfg
    unknownOverrideProfileCfg
    disabledOverrideProfileCfg
    invalidEnvNameProfileCfg
    unknownMcpCfg
    ;

  hasFailingAssertion = cfg: throws cfg.assertions;
in
check "home-claude-code" [
  # ------------------------------------------------------------------------------------------------
  # Instructions, statusline, and profile filtering
  # ------------------------------------------------------------------------------------------------
  {
    name = "CLAUDE.md includes shared instructions, Claude Code addendum, and extraInstructions";
    ok =
      let
        text = fullCfg.home.file.".claude/CLAUDE.md".text;
      in
      lib.hasInfix fullCfg.agents.resolved.instructions text
      && lib.hasInfix "## Claude Code" text
      && lib.hasInfix "## Local Notes" text
      && lib.all (a: a.assertion) fullCfg.assertions
      && lib.all (a: a.assertion) minimalHooksAndNoStatuslineCfg.assertions;
  }
  {
    name = "statusline populates catalog models, channelIds, custom models, costSources, and extraSettings";
    ok =
      let
        s = fullCfg.programs.claude-statusline.settings;
      in
      s.models.claude-opus-5-5 == "Claude Opus 5.5"
      && s.models."gw/claude-opus-5-5" == "Claude Opus 5.5"
      && s.models.custom-model == "Custom Model"
      && s.models.extra-model == "Extra Model"
      && lib.any (src: src.id == "demo-cost") s.cost_sources
      && s.refresh_interval == 30;
  }
  {
    name = "per-assistant disabledServers extends global disabledServers and enabledProfiles filters bundles";
    ok =
      let
        profilesPrefix = "${edgeCasesCfg.xdg.stateHome}/claude-code/profiles";
      in
      lib.elem "deepwiki" edgeCasesCfg.agents.claude-code.mcp.disabledServers
      && lib.elem "gitlab" edgeCasesCfg.agents.claude-code.mcp.disabledServers
      && builtins.attrNames edgeCasesCfg.agents.resolved.clientProfiles.claude-code == [ "custom" ]
      && !(edgeCasesCfg.home.file ? "${profilesPrefix}/official.d")
      && !(edgeCasesCfg.home.file ? "${profilesPrefix}/filtered-out.d")
      && edgeCasesCfg.home.file ? "${profilesPrefix}/custom.d"
      && lib.all (a: a.assertion) edgeCasesCfg.assertions;
  }

  # ------------------------------------------------------------------------------------------------
  # Assertions and validation
  # ------------------------------------------------------------------------------------------------
  {
    name = "api-key profile without baseUrl fails assertion";
    ok = hasFailingAssertion missingBaseUrlProfileCfg;
  }
  {
    name = "profileOverrides referencing unknown profile fails assertion";
    ok = hasFailingAssertion unknownOverrideProfileCfg;
  }
  {
    name = "profileOverrides referencing disabled profile fails assertion";
    ok = hasFailingAssertion disabledOverrideProfileCfg;
  }
  {
    name = "non-POSIX extraEnv key in profileOverrides fails assertion";
    ok = hasFailingAssertion invalidEnvNameProfileCfg;
  }
  {
    name = "unknown MCP server in enabledServers fails settings evaluation";
    ok = throws unknownMcpCfg.home.file.".claude/settings.json".source;
  }
]
