# ==================================================================================================
# Codex Home Manager Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness)
    assertionChecks
    check
    findPackage
    mkArtifactCheck
    mkEval
    ;
  inherit (harness.fixtures)
    conflictingCaAgents
    mkHttpMcp
    uniformDefaults
    ;

  evalCodex =
    cfg:
    mkEval {
      modules = [
        homeManagerModules.codex
        cfg
      ];
      baseConfig.agents.codex.enable = true;
    };

  # ------------------------------------------------------------------------------------------------
  # Fixtures
  # ------------------------------------------------------------------------------------------------
  fullCfg = evalCodex {
    home.preferXdgDirectories = true;

    agents = {
      models = {
        catalog = {
          "gpt-6.3-astra".channelId.openai = "openai/gpt-6.3-astra";
          "gpt-6.1-terra".channelId.openai = "openai/gpt-6.1-terra";

          "local-coder" = {
            name = "Local Coder";
            vendor = "local";
            apis = [ "openai-responses" ];
            contextWindow = 131072;
            maxTokens = 32768;
            autoCompactTokens = 96000;
            input = [ "text" ];
            reasoning = true;
            thinking = {
              mode = "effort";
              efforts = [
                "low"
                "medium"
                "high"
              ];
              defaultLevel = "medium";
            };
            channelId.local = "local/coder";
          };
        };

        defaults.local = uniformDefaults "local-coder";
      };

      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiUrls.openai-responses = "https://gw.example.test/openai/v1";
        apiKeyFile = "/run/secrets/gw-default";
        clientApiKeyFiles.codex = "/run/secrets/gw-codex";
        caCertFile = "/run/secrets/gw-ca.pem";
        extraHeaders.x-tenant = "demo";
        channels = {
          openai = {
            family = "gpt";
            nativeWebSearch = false;
          };
          local = {
            family = "local";
            nativeWebSearch = false;
          };
        };
      };

      profiles = {
        gw-gpt = {
          provider = "my-gateway";
          family = "gpt";
          channel = "openai";
          clients = [ "codex" ];
        };

        gw-local = {
          provider = "my-gateway";
          family = "local";
          channel = "local";
          clients = [ "codex" ];
        };

        claude-only = {
          provider = null;
          family = "claude";
          clients = [ "claude-code" ];
        };
      };

      mcp = {
        disabledServers = [
          "blocked"
          "extraBlocked"
        ];
        servers = {
          customHttp = mkHttpMcp "CustomHttp" "https://mcp.example.test/mcp" // {
            permissions = {
              allowTools = [ "list_items" ];
              gateTools = [
                {
                  tool = "delete_item";
                  reason = "Deletes an item";
                }
              ];
            };
          };

          blocked = mkHttpMcp "Blocked" "https://blocked.example.test/mcp";

          extraBlocked = mkHttpMcp "CustomHttp" "https://unused.example.test/mcp" // {
            permissions.gateTools = [
              {
                tool = "edit_item";
                reason = "Edits an item";
              }
            ];
          };
        };
      };

      codex = {
        auth.defaultProfile = "gw-gpt";
        desktop.enable = true;
      };
    };
  };

  renamedGptCfg = evalCodex {
    agents = {
      models.catalog."gpt-6.3-astra".channelId.renamed = "custom/renamed-gpt";
      providers.renamed-gw = {
        baseUrl = "https://renamed.example.test";
        channels.renamed = {
          family = "gpt";
          nativeWebSearch = false;
        };
      };
      profiles.renamed = {
        provider = "renamed-gw";
        family = "gpt";
        channel = "renamed";
        clients = [ "codex" ];
      };
    };
  };

  desktopDisabledCfg = evalCodex {
    agents.codex.desktop.enable = false;
  };

  fullSettings = fullCfg.agents.codex.finalSettings;
  fullStateDir = "${fullCfg.xdg.stateHome}/codex";

  profileFile =
    cfg: name: cfg.home.file."${cfg.xdg.stateHome}/codex/profiles/${name}.config.toml".source;
in
{
  home-codex = check "home-codex" (
    [
      # --------------------------------------------------------------------------------------------
      # Providers and profiles
      # --------------------------------------------------------------------------------------------
      {
        name = "custom providers configure base_url and auth while excluding other-client profiles";
        ok =
          fullSettings.model_providers.my-gateway.base_url == "https://gw.example.test/openai/v1"
          && fullSettings.model_providers.my-gateway.auth.args == [ "/run/secrets/gw-codex" ]
          && !(fullCfg.home.file ? "${fullStateDir}/profiles/claude-only.config.toml");
      }

      # --------------------------------------------------------------------------------------------
      # MCP
      # --------------------------------------------------------------------------------------------
      {
        name = "Codex reviewer policy describes only MCP gates for selected servers";
        ok =
          fullSettings.mcp_servers ? CustomHttp
          && !(fullSettings.mcp_servers ? Blocked)
          && lib.hasInfix "`delete_item` on the CustomHttp MCP server" fullSettings.auto_review.extra_policy
          && !(lib.hasInfix "`edit_item` on the CustomHttp MCP server" fullSettings.auto_review.extra_policy);
      }

      # --------------------------------------------------------------------------------------------
      # Desktop settings
      # --------------------------------------------------------------------------------------------
      {
        name = "codex desktop settings and chronicle feature are emitted when enabled and omitted when disabled";
        ok =
          let
            inherit (fullSettings) desktop;
            disabledSettings = desktopDisabledCfg.agents.codex.finalSettings;

            expectedSyncItems = {
              AGENTS_MD = "original";
              COMMANDS = "original";
              CONFIG = "original";
              HOOKS = "original";
              MCP_SERVER_CONFIG = "original";
              MEMORY = "original";
              PLUGINS = "original";
              SESSIONS = "original";
              SKILLS = "original";
              SUBAGENTS = "original";
            };
          in
          fullSettings ? desktop
          && desktop.codeFontSize == 14
          && desktop.dock-icon-preference == "app-default"
          && !(desktop ? hotkey-window-projectless-default-enabled)
          && desktop.external-agent-import-sync-item-types == expectedSyncItems
          && !desktop.show-educational-tips
          && !desktop.git-create-pull-request-as-draft
          && desktop.git-show-sidebar-pr-icons
          && desktop.notifications-turn-mode == "unfocused"
          && desktop.open-local-url-in-target-preference == "in-app-browser"
          && desktop.worktree-auto-cleanup-enabled
          && desktop.worktree-keep-count == 15
          && !desktop.autoInstallUpdatesWhenIdle
          && !desktop.pagesFullWidth
          && (
            !pkgs.stdenv.hostPlatform.isDarwin
            || fullSettings.plugins."unified-computer-use@openai-bundled".enabled
          )
          && fullSettings.features.chronicle
          && !(disabledSettings ? desktop)
          && !((disabledSettings.features or { }) ? chronicle);
      }
    ]
    ++
      assertionChecks
        {
          modules = [ homeManagerModules.codex ];
          baseConfig.agents.codex.enable = true;
        }
        [
          {
            name = "invalid auth.defaultProfile fails module assertion";
            config.agents.codex.auth.defaultProfile = "nonexistent";
            expected = "auth.defaultProfile 'nonexistent' is not an enabled profile";
          }
          {
            name = "referenced provider without baseUrl or openai-responses URL fails module assertion";
            config.agents = {
              providers.broken-gw.apiKeyFile = "/run/secrets/key";
              profiles.broken = {
                provider = "broken-gw";
                family = "gpt";
                clients = [ "codex" ];
              };
            };
            expected = "agents.providers.broken-gw must set apiUrls.openai-responses or baseUrl";
          }
          {
            name = "multiple distinct provider caCertFile values fail module assertion";
            config.agents = conflictingCaAgents "gpt";
            expected = "multiple distinct caCertFile values";
          }
        ]
  );

  home-codex-artifacts = mkArtifactCheck {
    name = "codex";
    script = ./check-artifacts.nu;

    artifacts = {
      gwGptProfile = profileFile fullCfg "gw-gpt";
      gwLocalProfile = profileFile fullCfg "gw-local";
      renamedProfile = profileFile renamedGptCfg "renamed";
      codexSwitch = lib.getExe (findPackage "codex-switch" fullCfg);
    };
  };
}
