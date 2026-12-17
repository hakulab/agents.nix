# ==================================================================================================
# Claude Code Home Manager Checks
# ==================================================================================================

{
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness)
    assertionChecks
    check
    homeDirectory
    mkArtifactCheck
    mkEval
    sampleSkill
    ;
  inherit (harness.fixtures) mkHttpMcp;

  # ------------------------------------------------------------------------------------------------
  # Helpers
  # ------------------------------------------------------------------------------------------------
  baseClaudeConfig = {
    agents.claude-code.enable = true;
  };

  evalClaude =
    cfg:
    mkEval {
      modules = [
        homeManagerModules.claude-code
        cfg
      ];
      baseConfig = baseClaudeConfig;
    };

  # ------------------------------------------------------------------------------------------------
  # Enabled configurations
  # ------------------------------------------------------------------------------------------------
  fullCfg = evalClaude {
    imports = [ homeManagerModules.agent-memory ];

    agents = {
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
          customHttp = mkHttpMcp "CustomHttp" "https://mcp.example.test/mcp" // {
            headers.X-Custom = "demo";
            headerFiles.X-Secret = "/run/secrets/mcp-header";
            bearerTokenFile = "/run/secrets/mcp-bearer";
            authCommand = [
              "example-auth"
              "--token"
            ];
            extraCaCerts = [ "/run/secrets/mcp-ca.pem" ];
            noProxy = true;
            startupTimeout = 45;
            permissions.allowTools = [ "list_items" ];
          };

          unusedHttp = mkHttpMcp "CustomHttp" "https://unused.example.test/mcp" // {
            permissions.allowTools = [ "edit_item" ];
          };
        };
      };

      skills.sources.trusted-skill = {
        source = sampleSkill;
        trustedScripts = [ "scripts/check.sh" ];
      };

      claude-code = {
        auth.profileOverrides.gw-claude = {
          extraEnv.OVERRIDE_FLAG = "yes";
        };

        plugins.lspPlugins = true;

        statusline.costSources = [
          {
            id = "demo-cost";
            source.type = "http";
          }
        ];
      };
    };
  };

  edgeCasesCfg = evalClaude {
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

      profiles = {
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

      claude-code.auth = {
        defaultProfile = "custom";
        profileOverrides.custom.nativeWebSearch = false;
      };
    };
  };

  settingsFile = cfg: cfg.home.file.".claude/settings.json".source;
  profileDir = cfg: name: cfg.home.file."${cfg.xdg.stateHome}/claude-code/profiles/${name}.d".source;
in
{
  home-claude-code = check "home-claude-code" (
    [
      # --------------------------------------------------------------------------------------------
      # Instructions and statusline
      # --------------------------------------------------------------------------------------------
      {
        name = "CLAUDE.md includes shared instructions and Claude Code addendum";
        ok =
          let
            text = fullCfg.home.file.".claude/CLAUDE.md".text;
          in
          lib.hasInfix fullCfg.agents.resolved.instructions text && lib.hasInfix "## Claude Code" text;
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
    ]
    ++
      assertionChecks
        {
          modules = [ homeManagerModules.claude-code ];
          baseConfig = baseClaudeConfig;
        }
        [
          {
            name = "api-key profile without baseUrl fails assertion";
            config.agents = {
              providers.broken-api.apiKeyFile = "/run/secrets/token";
              profiles.broken-api = {
                provider = "broken-api";
                family = "claude";
                clients = [ "claude-code" ];
              };
            };
            expected = "profile 'broken-api' (api-key) requires baseUrl";
          }
          {
            name = "profileOverrides referencing unknown profile fails assertion";
            config.agents.claude-code.auth.profileOverrides.nonexistent.nativeWebSearch = false;
            expected = "unknown or disabled profile(s): nonexistent";
          }
          {
            name = "non-POSIX extraEnv key in profileOverrides fails assertion";
            config.agents.claude-code.auth.profileOverrides.official.extraEnv."1INVALID" = "nope";
            expected = "extraEnv keys that are not valid POSIX variable names";
          }
        ]
  );

  home-claude-code-artifacts = mkArtifactCheck {
    name = "claude-code";
    script = ./check-artifacts.nu;

    artifacts = {
      settings = settingsFile fullCfg;
      wrapper = "${fullCfg.programs.claude-code.package}/bin/claude";
      profiles = {
        gateway = profileDir fullCfg "gw-claude";
        alternate = profileDir fullCfg "gw-alt";
        oauth = profileDir fullCfg "official-token";
        custom = profileDir edgeCasesCfg "custom";
        identity = profileDir edgeCasesCfg "identity-anthropic";
      };
    };

    env.HOME_DIRECTORY = homeDirectory;
  };
}
