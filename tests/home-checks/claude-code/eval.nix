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
    name = "global disabledServers filters MCP servers";
    ok =
      !(lib.elem "deepwiki" edgeCasesCfg.agents.resolved.mcp.enabledServerNames)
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
    name = "non-POSIX extraEnv key in profileOverrides fails assertion";
    ok = hasFailingAssertion invalidEnvNameProfileCfg;
  }
]
