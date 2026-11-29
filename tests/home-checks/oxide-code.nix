# ==================================================================================================
# oxide-code Home Manager Module Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  homeModules,
}:

let
  inherit (harness)
    check
    throws
    evalHomeWith
    mkStub
    ;

  stubOx = mkStub "ox";

  combinedCfg =
    evalHomeWith
      [
        homeModules.shared
        homeModules.oxide-code
      ]
      {
        agents = {
          providers.my-gateway = {
            baseUrl = "https://gw.example.test";
            apiUrls = {
              anthropic-messages = "https://gw.example.test/anthropic";
              openai-responses = "https://gw.example.test/openai";
            };
            apiKeyFile = "/run/secrets/gw-default";
            clientApiKeyFiles.oxide-code = "/run/secrets/gw-ox";
            channels.anthropic = {
              family = "claude";
              nativeWebSearch = false;
            };
          };

          profiles = {
            gw-claude = {
              provider = "my-gateway";
              family = "claude";
              channel = "anthropic";
            };

            gw-gpt = {
              provider = "my-gateway";
              family = "gpt";
            };
          };

          oxide-code = {
            enable = true;
            package = stubOx;
            auth.defaultProfile = "gw-claude";
          };
        };
      };

  filteredProfilesCfg = evalHomeWith [ homeModules.oxide-code ] {
    agents = {
      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiKeyFile = "/run/secrets/gw-key";
      };

      profiles.gw-claude = {
        provider = "my-gateway";
        family = "claude";
      };

      oxide-code = {
        enable = true;
        package = stubOx;
        auth.enabledProfiles = [ "official" ];
      };
    };
  };

  invalidDefaultCfg = evalHomeWith [ homeModules.oxide-code ] {
    agents.oxide-code = {
      enable = true;
      package = stubOx;
      auth.defaultProfile = "missing-profile";
    };
  };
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
