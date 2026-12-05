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
    edgeCasesCfg
    missingBaseUrlProfileCfg
    unknownOverrideProfileCfg
    disabledOverrideProfileCfg
    invalidEnvNameProfileCfg
    ;

  hasFailingAssertion = cfg: throws cfg.assertions;
in
check "home-claude-code" [
  # ------------------------------------------------------------------------------------------------
  # Instructions, statusline, and profile filtering
  # ------------------------------------------------------------------------------------------------
  {
    name = "CLAUDE.md includes shared instructions and Claude Code addendum";
    ok =
      let
        text = fullCfg.home.file.".claude/CLAUDE.md".text;
      in
      lib.hasInfix fullCfg.agents.resolved.instructions text
      && lib.hasInfix "## Claude Code" text
      && lib.all (a: a.assertion) fullCfg.assertions;
  }
  {
    name = "statusline populates catalog models, channelIds, and costSources";
    ok =
      let
        s = fullCfg.programs.statusline.settings;
      in
      s.models.claude-opus-5-5 == "Claude Opus 5.5"
      && s.models."gw/claude-opus-5-5" == "Claude Opus 5.5"
      && lib.any (src: src.id == "demo-cost") s.cost_sources;
  }
  {
    name = "global disabledServers filters MCP servers and enabledProfiles filters bundles";
    ok =
      let
        profilesPrefix = "${edgeCasesCfg.xdg.stateHome}/claude-code/profiles";
      in
      !(lib.elem "deepwiki" edgeCasesCfg.agents.resolved.mcp.enabledServerNames)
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
]
