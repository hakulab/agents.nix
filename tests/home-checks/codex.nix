# ==================================================================================================
# Codex Module Evaluation Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeModules,
  mkCodexModelCatalog,
}:

let
  inherit (harness)
    check
    throws
    evalModules
    sampleSkill
    ;

  evalCodex =
    extraModule:
    evalModules [
      homeModules.codex
      extraModule
    ];

  # ------------------------------------------------------------------------------------------------
  # Fixtures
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

  fullResolvedProfiles = fullCfg.agents.resolved.resolveProfiles {
    nativeFamily = "gpt";
    client = "codex";
  };

  localCustomCatalog = mkModelCatalog fullCfg fullResolvedProfiles.gw-local;
  localCustomSlugs =
    map (model: model.slug)
      (builtins.fromJSON localCustomCatalog.modelMetadata).models;

  renamedResolvedProfiles = renamedGptCfg.agents.resolved.resolveProfiles {
    nativeFamily = "gpt";
    client = "codex";
  };

  renamedGptCatalog = mkModelCatalog renamedGptCfg renamedResolvedProfiles.renamed;

  fullStateDir = "${fullCfg.xdg.stateHome}/codex";
  noResearcherStateDir = "${noResearcherCfg.xdg.stateHome}/codex";
  filteredStateDir = "${filteredProfilesCfg.xdg.stateHome}/codex";

  readProfile =
    cfg: stateDir: name:
    builtins.fromJSON (
      builtins.unsafeDiscardStringContext
        cfg.home.file."${stateDir}/profiles/${name}.config.toml".source.value
    );

  fullGwGptProfile = readProfile fullCfg fullStateDir "gw-gpt";
  fullGwLocalProfile = readProfile fullCfg fullStateDir "gw-local";
  noResearcherOfficialProfile = readProfile noResearcherCfg noResearcherStateDir "official";

  fullSettings = fullCfg.agents.codex.finalSettings;
in
check "home-codex" [
  # ------------------------------------------------------------------------------------------------
  # Providers, profiles, and model catalogs
  # ------------------------------------------------------------------------------------------------
  {
    name = "custom providers and profiles emit model catalogs while excluding other-client profiles";
    ok =
      fullSettings.model_providers.my-gateway.base_url == "https://gw.example.test/openai/v1"
      && fullSettings.model_providers.my-gateway.auth.args == [ "/run/secrets/gw-codex" ]
      && !(fullCfg.home.file ? "${fullStateDir}/profiles/claude-only.config.toml")
      && fullGwGptProfile.model == "openai/gpt-6.2-sol"
      && fullGwGptProfile ? model_catalog_json
      && fullGwGptProfile ? model_auto_compact_token_limit
      && fullGwLocalProfile.model == "local/coder"
      && fullGwLocalProfile ? model_catalog_json
      && !(fullGwLocalProfile ? model_auto_compact_token_limit)
      && lib.all (a: a.assertion) fullCfg.assertions;
  }
  {
    name = "auth.enabledProfiles allowlist filters installed Codex profiles and model_providers";
    ok =
      builtins.attrNames filteredProfilesCfg.agents.resolved.clientProfiles.codex == [ "official" ]
      && filteredProfilesCfg.home.file ? "${filteredStateDir}/profiles/official.config.toml"
      && !(filteredProfilesCfg.home.file ? "${filteredStateDir}/profiles/gw-gpt.config.toml")
      && !(filteredProfilesCfg.agents.codex.finalSettings ? model_providers)
      && lib.all (a: a.assertion) filteredProfilesCfg.assertions;
  }
  {
    name = "slugPrefix falls back to empty when default modelId does not end with modelKey";
    ok =
      lib.hasInfix "--arg prefix ''" renamedGptCatalog.buildCommand
      && !(lib.hasInfix "--arg prefix 'custom/renamed-gpt'" renamedGptCatalog.buildCommand);
  }
  {
    name = "custom model catalog includes distinct prose workload model";
    ok = lib.elem "local/coder" localCustomSlugs && lib.elem "local/writer" localCustomSlugs;
  }
  {
    name = "explorer override is omitted when researcher agent is disabled";
    ok =
      noResearcherOfficialProfile.agents ? implementer
      && !(noResearcherOfficialProfile.agents ? researcher)
      && !(noResearcherOfficialProfile.agents ? explorer);
  }

  # ------------------------------------------------------------------------------------------------
  # MCP reviewer policy and gate filtering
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
  # Assertions and validation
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
    name = "enabledServers referencing an unavailable MCP server fails settings evaluation";
    ok = throws missingMcpServerCfg.agents.codex.finalSettings.mcp_servers;
  }
  {
    name = "multiple distinct provider caCertFile values fail module assertions";
    ok = throws conflictingCaCertCfg.assertions;
  }
]
