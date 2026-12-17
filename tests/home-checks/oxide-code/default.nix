# ==================================================================================================
# Oxide Code Home Manager Checks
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
    findPackage
    mkArtifactCheck
    mkEval
    stubs
    throws
    ;
  inherit (harness.fixtures)
    conflictingCaAgents
    gatewayAgents
    missingBaseUrlAgents
    mkHttpMcp
    ;

  # ------------------------------------------------------------------------------------------------
  # Helpers
  # ------------------------------------------------------------------------------------------------
  stubOx = stubs.flake-catalog.oxide-code;

  oxideCodeBase = {
    agents.oxide-code.enable = true;
  };

  evalOx =
    cfg:
    mkEval {
      modules = [
        homeManagerModules.oxide-code
        cfg
      ];
      baseConfig = oxideCodeBase;
    };

  evalOxWith =
    modules:
    mkEval {
      modules = [ homeManagerModules.oxide-code ] ++ modules;
      baseConfig = oxideCodeBase;
    };

  evalAcpWith =
    modules:
    mkEval {
      modules = [ homeManagerModules.acp ] ++ modules;
      baseConfig.agents.acp.enable = true;
    };

  # ------------------------------------------------------------------------------------------------
  # Core fixtures
  # ------------------------------------------------------------------------------------------------
  minimalCfg = evalOx { };

  noInstructionsCfg = evalOx {
    agents.instructions = {
      enable = false;
      extraSections = "";
    };
  };

  workmuxDisabledCfg = evalOxWith [
    homeManagerModules.workmux
    {
      agents.workmux.enable = false;
    }
  ];

  agentMemoryMcpCfg = evalOx {
    agents.mcp.presets.agentMemory.enable = true;
  };

  agentMemoryMcpFallbackCfg = evalOx {
    programs.oxide-code.defaultPlugins.memory = false;
    agents.mcp.presets.agentMemory.enable = true;
  };

  multiCaCfg = evalOx {
    agents = conflictingCaAgents "gpt";
  };

  customModelsCfg = evalOx {
    agents = {
      models = {
        catalog = {
          custom-coder = {
            name = "Custom Coder";
            apis = [ "openai-responses" ];
            contextWindow = 128000;
            maxTokens = 16384;
            reasoning = true;
            thinking.efforts = [
              "low"
              "high"
            ];
            input = [
              "text"
              "image"
            ];
            cost = {
              input = 3.0;
              output = 15.0;
            };
          };
          claude-opus-5-5.maxAttachmentBytes = 10485760;
        };

        defaults.custom = {
          default = "custom-coder";
          flagship = "custom-coder";
          standard = "custom-coder";
          mini = "custom-coder";
        };

        familyApis.custom = "openai-responses";
      };

      providers.custom-gw = {
        baseUrl = "https://custom.example.test";
        apiKeyFile = "/run/secrets/custom-key";
      };

      profiles = {
        custom-dev = {
          provider = "custom-gw";
          family = "custom";
        };
        builtin-dev = {
          provider = "custom-gw";
          family = "claude";
        };
      };
    };
  };

  combinedCfg = evalOxWith [
    homeManagerModules.workmux
    {
      agents = lib.recursiveUpdate gatewayAgents {
        models.catalog = {
          claude-opus-5-5 = {
            channelCost.anthropic = {
              input = 1.0;
              output = 2.0;
              cacheRead = 0.1;
              cacheWrite = 0.2;
            };
            channelBilledCost.anthropic = {
              input = 15.0;
              output = 75.0;
              cacheRead = 1.5;
              cacheWrite = 18.75;
            };
          };
          claude-sonnet-5-5 = {
            channelId.anthropic = "anthropic/claude-sonnet-5-5";
            channelCost.anthropic = {
              input = 3.0;
              output = 15.0;
            };
          };
        };

        modelCall = {
          enable = true;
          baseUrl = "https://gw.example.test";
          apiKeyFile = "/run/secrets/model-call-key";
        };

        mcp = {
          disabledServers = [ "excluded" ];
          servers = {
            local = {
              displayName = "Local";
              command = [ "example-mcp" ];
            };
            excluded = mkHttpMcp "Excluded" "https://excluded.example.test/mcp";
          };
        };

        oxide-code.auth.defaultProfile = "work-claude";
      };
    }
  ];

  # ------------------------------------------------------------------------------------------------
  # ACP fixtures
  # ------------------------------------------------------------------------------------------------
  acpEnabledCfg = evalAcpWith [
    homeManagerModules.oxide-code
    oxideCodeBase
  ];

  standaloneAcpCfg = evalAcpWith [
    homeManagerModules.oxide-code
    {
      agents.acp.oxideCodeAdapter.enable = true;
    }
  ];

  # ------------------------------------------------------------------------------------------------
  # Negative fixtures
  # ------------------------------------------------------------------------------------------------
  missingBaseUrlCfg = evalOx { agents = missingBaseUrlAgents; };

  invalidMcpNameCfg =
    displayName:
    evalOx {
      agents.mcp.servers.bad = mkHttpMcp displayName "https://bad.example.test/mcp";
    };
in
{
  home-oxide-code = check "home-oxide-code" (
    [
      # --------------------------------------------------------------------------------------------
      # Gating and optional files
      # --------------------------------------------------------------------------------------------
      {
        name = "ox/AGENTS.md is omitted when instructions are disabled and extraSections is empty";
        ok =
          minimalCfg.xdg.configFile ? "ox/AGENTS.md" && !(noInstructionsCfg.xdg.configFile ? "ox/AGENTS.md");
      }
      {
        name = "optional files and hooks are omitted on minimal and built-in configs";
        ok =
          !(minimalCfg.xdg.configFile ? "ox/guard.toml")
          && !(minimalCfg.xdg.configFile ? "ox/mcp.toml")
          && !(minimalCfg.xdg.configFile ? "ox/models.toml")
          && !(combinedCfg.xdg.configFile ? "ox/guard.toml")
          && !(combinedCfg.xdg.configFile ? "ox/mcp.toml")
          && !(combinedCfg.xdg.configFile ? "ox/models.toml")
          && customModelsCfg.xdg.configFile ? "ox/models.toml"
          && !(minimalCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-comment-gate")
          && combinedCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-comment-gate";
      }
      {
        name = "agentMemory MCP preset is excluded from config.toml mcp only when defaultPlugins.memory is enabled";
        ok =
          lib.elem "agentMemory" agentMemoryMcpCfg.agents.resolved.mcp.enabledServerNames
          && !(agentMemoryMcpCfg.programs.oxide-code.settings ? mcp)
          && agentMemoryMcpFallbackCfg.programs.oxide-code.settings ? mcp;
      }

      # --------------------------------------------------------------------------------------------
      # Providers and MCP
      # --------------------------------------------------------------------------------------------
      {
        name = "distinct provider caCertFile paths evaluate cleanly without CA conflict";
        ok =
          multiCaCfg.xdg.configFile ? "ox/config.toml" && !(multiCaCfg.xdg.configFile ? "ox/models.toml");
      }
      {
        name = "provider without baseUrl or matching apiUrls throws when generating config.toml";
        ok = throws missingBaseUrlCfg.xdg.configFile."ox/config.toml".source;
      }
      {
        name = "MCP display names that are empty or contain __ or : throw when generating config.toml";
        ok =
          throws (invalidMcpNameCfg "").xdg.configFile."ox/config.toml".source
          && throws (invalidMcpNameCfg "bad__name").xdg.configFile."ox/config.toml".source
          && throws (invalidMcpNameCfg "bad:name").xdg.configFile."ox/config.toml".source;
      }

      # --------------------------------------------------------------------------------------------
      # ACP integration
      # --------------------------------------------------------------------------------------------
      {
        name = "enabling oxide-code with acp auto-enables oxideCodeAdapter and installs ox once";
        ok =
          acpEnabledCfg.agents.acp.oxideCodeAdapter.enable
          &&
            acpEnabledCfg.home.file.".acpx/config.json".source.value.agents.ox.argv == [
              "${acpEnabledCfg.home.profileDirectory}/bin/ox"
              "acp"
            ]
          && lib.count (pkg: pkg == stubOx) acpEnabledCfg.home.packages == 1;
      }
      {
        name = "standalone oxideCodeAdapter installs fallback package when oxide-code is disabled";
        ok =
          !standaloneAcpCfg.agents.oxide-code.enable
          && findPackage "ox" standaloneAcpCfg == stubOx
          && lib.count (pkg: pkg == stubOx) standaloneAcpCfg.home.packages == 1
          &&
            standaloneAcpCfg.home.file.".acpx/config.json".source.value.agents.ox.argv == [
              "${standaloneAcpCfg.home.profileDirectory}/bin/ox"
              "acp"
            ];
      }
    ]
    ++
      assertionChecks
        {
          modules = [ homeManagerModules.oxide-code ];
          baseConfig = oxideCodeBase;
        }
        [
          {
            name = "invalid auth.defaultProfile fails module assertion";
            config.agents.oxide-code.auth.defaultProfile = "missing-profile";
            expected = "auth.defaultProfile 'missing-profile' is not an enabled oxide-code profile";
          }
        ]
  );

  home-oxide-code-artifacts = mkArtifactCheck {
    name = "oxide-code";
    script = ./check-artifacts.nu;

    artifacts = {
      configToml = combinedCfg.xdg.configFile."ox/config.toml".source;
      minimalConfigToml = minimalCfg.xdg.configFile."ox/config.toml".source;
      workmuxDisabledConfigToml = workmuxDisabledCfg.xdg.configFile."ox/config.toml".source;
      customModelsToml = customModelsCfg.xdg.configFile."ox/models.toml".source;
      customModelsConfigToml = customModelsCfg.xdg.configFile."ox/config.toml".source;
      localMcpCommand = combinedCfg.agents.resolved.mcp.servers.local.command;
      multiCaConfigToml = multiCaCfg.xdg.configFile."ox/config.toml".source;
      profiles = lib.genAttrs [
        "reviewer"
        "implementer"
      ] (role: combinedCfg.xdg.configFile."ox/profiles/${role}.md".source);
      minimalProfiles.implementer = minimalCfg.xdg.configFile."ox/profiles/implementer.md".source;
      dataHome = combinedCfg.xdg.dataHome;
      minimalDataHome = minimalCfg.xdg.dataHome;
    };
  };
}
