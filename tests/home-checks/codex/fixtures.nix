# ==================================================================================================
# Codex Home Manager Fixtures
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
  mkCodexModelCatalog,
}:

let
  inherit (harness)
    evalModules
    sampleSkill
    ;

  evalCodex =
    extraModule:
    evalModules [
      homeManagerModules.codex
      extraModule
    ];

  # ------------------------------------------------------------------------------------------------
  # Core fixtures
  # ------------------------------------------------------------------------------------------------
  fullCfg = evalCodex {
    home.preferXdgDirectories = true;

    agents = {
      models = {
        catalog = {
          "gpt-6.2-astra".channelId.openai = "openai/gpt-6.2-astra";
          "gpt-6.2-sol".channelId.openai = "openai/gpt-6.2-sol";
          "gpt-6-luna".channelId.openai = "openai/gpt-6-luna";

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

          "local-writer" = {
            name = "Local Writer";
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
            channelId.local = "local/writer";
          };
        };

        defaults.local = {
          default = "local-coder";
          flagship = "local-coder";
          standard = "local-coder";
          mini = "local-coder";
        };
      };

      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiUrls.openai-responses = "https://gw.example.test/openai/v1";
        apiKeyFile = "/run/secrets/gw-default";
        clientApiKeyFiles.codex = "/run/secrets/gw-codex";
        caCertFile = "/run/secrets/gw-ca.pem";
        extraHeaders."x-tenant" = "demo";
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
          proseModel = "local-writer";
          clients = [ "codex" ];
        };

        claude-only = {
          provider = null;
          family = "claude";
          clients = [ "claude-code" ];
        };
      };

      mcp = {
        disabledServers = [ "blocked" ];
        presets.deepwiki.enable = true;
        servers = {
          customHttp = {
            type = "http";
            displayName = "CustomHttp";
            url = "https://mcp.example.test/mcp";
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

          blocked = {
            type = "http";
            displayName = "Blocked";
            url = "https://blocked.example.test/mcp";
          };

          extraBlocked = {
            type = "http";
            displayName = "CustomHttp";
            url = "https://unused.example.test/mcp";
            permissions.gateTools = [
              {
                tool = "edit_item";
                reason = "Edits an item";
              }
            ];
          };
        };
      };

      skills.sources.trusted = {
        source = sampleSkill;
        trustedScripts = [ "scripts/check.sh" ];
      };

      codex = {
        enable = true;
        auth.defaultProfile = "gw-gpt";
        mcp.disabledServers = [ "extraBlocked" ];
      };
    };
  };

  noResearcherCfg = evalCodex {
    agents.codex = {
      enable = true;
      agents.enabledAgents = [ "implementer" ];
    };
  };

  renamedGptCfg = evalCodex {
    agents = {
      models.catalog."gpt-6.2-sol".channelId.renamed = "custom/renamed-gpt";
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
      codex.enable = true;
    };
  };

  filteredProfilesCfg = evalCodex {
    agents = {
      providers.my-gw = {
        baseUrl = "https://gw.example.test";
        apiKeyFile = "/run/secrets/gw-key";
      };

      profiles.gw-gpt = {
        provider = "my-gw";
        family = "gpt";
        clients = [ "codex" ];
      };

      codex = {
        enable = true;
        auth.enabledProfiles = [ "official" ];
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Negative assertion fixtures
  # ------------------------------------------------------------------------------------------------
  invalidDefaultProfileCfg = evalCodex {
    agents.codex = {
      enable = true;
      auth.defaultProfile = "nonexistent";
    };
  };

  missingProviderBaseUrlCfg = evalCodex {
    agents = {
      providers.broken-gw = {
        apiKeyFile = "/run/secrets/key";
      };
      profiles.broken = {
        provider = "broken-gw";
        family = "gpt";
        clients = [ "codex" ];
      };
      codex.enable = true;
    };
  };

  missingMcpServerCfg = evalCodex {
    agents.codex = {
      enable = true;
      mcp.enabledServers = [ "does-not-exist" ];
    };
  };

  conflictingCaCertCfg = evalCodex {
    agents = {
      providers = {
        gw-a = {
          baseUrl = "https://gw-a.example.test";
          caCertFile = "/run/secrets/ca-a.pem";
        };
        gw-b = {
          baseUrl = "https://gw-b.example.test";
          caCertFile = "/run/secrets/ca-b.pem";
        };
      };
      profiles = {
        a = {
          provider = "gw-a";
          family = "gpt";
          clients = [ "codex" ];
        };
        b = {
          provider = "gw-b";
          family = "gpt";
          clients = [ "codex" ];
        };
      };
      codex.enable = true;
    };
  };

  mkModelCatalog =
    cfg:
    mkCodexModelCatalog {
      inherit pkgs lib;
      codexPackage = cfg.agents.codex.package;
    };

  readProfile =
    cfg: stateDir: name:
    builtins.fromJSON (
      builtins.unsafeDiscardStringContext
        cfg.home.file."${stateDir}/profiles/${name}.config.toml".source.value
    );
in
{
  inherit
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
}
