# ==================================================================================================
# Claude Code Home Manager Fixtures
# ==================================================================================================

{
  harness,
  homeManagerModules,
}:

let
  inherit (harness) evalHomeWith mkStub sampleSkill;

  stubClaude = mkStub "claude";
  stubStatusline = mkStub "statusline";

  # ------------------------------------------------------------------------------------------------
  # Enabled configurations
  # ------------------------------------------------------------------------------------------------
  fullCfg =
    evalHomeWith
      [
        homeManagerModules.shared
        homeManagerModules.claude-code
      ]
      {
        agents = {
          browser.chromiumPackage = null;

          permissions = {
            ownRepositories = [ "github.com/example-org" ];
          };

          models.catalog = {
            claude-opus-5-5.channelId = {
              anthropic = "gw/claude-opus-5-5";
              alt = "alt/claude-opus-5-5";
            };
            claude-sonnet-5-5.channelId = {
              anthropic = "gw/claude-sonnet-5-5";
              alt = "alt/claude-sonnet-5-5";
            };
            claude-haiku-5-5.channelId = {
              anthropic = "gw/claude-haiku-5-5";
              alt = "alt/claude-haiku-5-5";
            };
            gemini-4-neon.channelId.google = "google/gemini-4-neon";
          };

          providers.example-gateway = {
            baseUrl = "https://gw.example.test";
            apiUrls.anthropic-messages = "https://gw.example.test/anthropic";
            apiKeyFile = "/run/secrets/gw-key";
            clientApiKeyFiles.claude-code = "/run/secrets/gw-claude-key";
            caCertFile = "/run/secrets/gw-ca.pem";
            extraHeaders.x-tenant = "demo";
            extraEnv.CUSTOM_PROVIDER_FLAG = "1";
            channels = {
              anthropic = {
                family = "claude";
                nativeWebSearch = false;
              };
              alt = {
                family = "claude";
                nativeWebSearch = false;
              };
              google = {
                family = "gemini";
                nativeWebSearch = false;
              };
            };
          };

          profiles = {
            gw-claude = {
              provider = "example-gateway";
              family = "claude";
              channel = "anthropic";
              clients = [ "claude-code" ];
            };

            gw-alt = {
              provider = "example-gateway";
              family = "claude";
              channel = "alt";
              clients = [ "claude-code" ];
            };

            official-token = {
              provider = null;
              family = "claude";
              oauthTokenFile = "/run/secrets/claude-oauth";
              clients = [ "claude-code" ];
            };
          };

          modelCall = {
            enable = true;
            baseUrl = "https://gw.example.test";
            apiKeyFile = "/run/secrets/model-call-key";
          };

          mcp = {
            disabledServers = [
              "deepwiki"
              "unusedHttp"
            ];
            presets = {
              deepwiki.enable = true;
              github.enable = true;
            };
            servers = {
              customHttp = {
                type = "http";
                displayName = "CustomHttp";
                url = "https://mcp.example.test/mcp";
                permissions.allowTools = [ "list_items" ];
              };

              unusedHttp = {
                type = "http";
                displayName = "CustomHttp";
                url = "https://unused.example.test/mcp";
                permissions.allowTools = [ "edit_item" ];
              };
            };
          };

          skills.sources.trusted-skill = {
            source = sampleSkill;
            trustedScripts = [ "scripts/check.sh" ];
          };

          claude-code = {
            enable = true;
            package = stubClaude;

            auth.profileOverrides.gw-claude = {
              extraEnv.OVERRIDE_FLAG = "yes";
            };

            plugins.lspPlugins = true;

            statusline = {
              package = stubStatusline;
              costSources = [
                {
                  id = "demo-cost";
                  source.type = "http";
                }
              ];
            };
          };
        };
      };

  edgeCasesCfg =
    evalHomeWith
      [
        homeManagerModules.shared
        homeManagerModules.claude-code
      ]
      {
        agents = {
          models.catalog.claude-opus-5-5.channelId.anthropic = "claude-opus-5-5";

          providers.identity-gateway = {
            baseUrl = "https://identity.example.test";
            apiKeyFile = "/run/secrets/identity-key";
            channels.anthropic = {
              family = "claude";
              nativeWebSearch = false;
            };
          };

          mcp = {
            disabledServers = [ "deepwiki" ];
            presets = {
              deepwiki.enable = true;
              github.enable = true;
              gitlab.enable = true;
            };
          };

          profiles = {
            filtered-out = {
              provider = null;
              family = "claude";
              clients = [ "claude-code" ];
            };

            custom = {
              provider = null;
              family = "claude";
              clients = [ "claude-code" ];
            };

            identity-anthropic = {
              provider = "identity-gateway";
              family = "claude";
              channel = "anthropic";
              clients = [ "claude-code" ];
            };
          };

          claude-code = {
            enable = true;
            package = stubClaude;
            statusline.package = stubStatusline;
            auth = {
              defaultProfile = "custom";
              profileOverrides.custom.nativeWebSearch = false;
            };
          };
        };
      };

  # ------------------------------------------------------------------------------------------------
  # Negative assertion fixtures
  # ------------------------------------------------------------------------------------------------
  missingBaseUrlProfileCfg = evalHomeWith [ homeManagerModules.claude-code ] {
    agents = {
      providers.broken-api = {
        apiKeyFile = "/run/secrets/token";
      };

      profiles.broken-api = {
        provider = "broken-api";
        family = "claude";
        clients = [ "claude-code" ];
      };

      claude-code = {
        enable = true;
        package = stubClaude;
        statusline.package = stubStatusline;
      };
    };
  };

  unknownOverrideProfileCfg = evalHomeWith [ homeManagerModules.claude-code ] {
    agents.claude-code = {
      enable = true;
      package = stubClaude;
      statusline.package = stubStatusline;
      auth.profileOverrides.nonexistent.nativeWebSearch = false;
    };
  };

  invalidEnvNameProfileCfg = evalHomeWith [ homeManagerModules.claude-code ] {
    agents.claude-code = {
      enable = true;
      package = stubClaude;
      statusline.package = stubStatusline;
      auth.profileOverrides.official.extraEnv."1INVALID" = "nope";
    };
  };
in
{
  inherit
    fullCfg
    edgeCasesCfg
    missingBaseUrlProfileCfg
    unknownOverrideProfileCfg
    invalidEnvNameProfileCfg
    ;
}
