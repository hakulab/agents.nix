# ==================================================================================================
# oxide-code Home Manager Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  fixtures,
}:

let
  inherit (harness) check throws;

  inherit (fixtures)
    combinedCfg
    filteredProfilesCfg
    invalidDefaultCfg
    ;
in
check "home-oxide-code" [
  {
    name = "Anthropic profiles are installed while non-Anthropic profiles are excluded";
    ok =
      let
        stateDir = "${combinedCfg.xdg.stateHome}/oxide-code";
      in
      builtins.attrNames combinedCfg.agents.resolved.clientProfiles.oxide-code == [
        "gw-claude"
        "official"
      ]
      && combinedCfg.home.file ? "${stateDir}/profiles/official.env.sh"
      && combinedCfg.home.file ? "${stateDir}/profiles/gw-claude.env.sh"
      && !(combinedCfg.home.file ? "${stateDir}/profiles/gw-gpt.env.sh")
      && lib.all (a: a.assertion) combinedCfg.assertions;
  }
  {
    name = "auth.enabledProfiles allowlist filters installed profile scripts";
    ok =
      let
        stateDir = "${filteredProfilesCfg.xdg.stateHome}/oxide-code";
      in
      filteredProfilesCfg.home.file ? "${stateDir}/profiles/official.env.sh"
      && !(filteredProfilesCfg.home.file ? "${stateDir}/profiles/gw-claude.env.sh")
      && lib.all (a: a.assertion) filteredProfilesCfg.assertions;
  }
  {
    name = "invalid auth.defaultProfile fails module assertion";
    ok = throws invalidDefaultCfg.assertions;
  }
]
