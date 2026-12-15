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
    mkStub
    sampleSkill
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
  stubOx = mkStub "ox";
  stubAgentMemory = mkStub "agent-memory";

  oxideCodeBase = {
    agents.oxide-code = {
      enable = true;
      package = stubOx;
    };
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

  skillsCfg = evalOx {
    agents.skills.sources.sample = sampleSkill;
  };

  agentMemoryMcpCfg = evalOx {
    agents.mcp.presets.agentMemory = {
      enable = true;
      package = stubAgentMemory;
    };
  };

  agentMemoryMcpFallbackCfg = evalOx {
    programs.oxide-code.defaultPlugins.memory = false;
    agents.mcp.presets.agentMemory = {
      enable = true;
      package = stubAgentMemory;
    };
  };

  multiCaCfg = evalOx {
    agents = conflictingCaAgents "gpt";
  };

  combinedCfg = evalOx {
    agents = lib.recursiveUpdate gatewayAgents {
      providers.my-gateway = {
        clientApiKeyFiles.oxide-code = "/run/secrets/gw-ox";
        caCertFile = "/run/secrets/gw-ca.pem";
        extraHeaders.x-tenant = "acme";
      };

      mcp = {
        disabledServers = [ "excluded" ];
        servers = {
          local = {
            displayName = "Local";
            command = [ "example-mcp" ];
          };
          remote = mkHttpMcp "Remote" "https://mcp.example.test/mcp";
          excluded = mkHttpMcp "Excluded" "https://excluded.example.test/mcp";
        };
      };

      oxide-code.auth.defaultProfile = "work-claude";
    };
  };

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
      agents.acp.oxideCodeAdapter = {
        enable = true;
        package = stubOx;
      };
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
      # Minimal enable and skills
      # --------------------------------------------------------------------------------------------
      {
        name = "minimal enable delegates to programs.oxide-code with defaultPlugins.memory and defaultSkills";
        ok =
          minimalCfg.programs.oxide-code.enable
          && minimalCfg.programs.oxide-code.defaultPlugins.memory
          && minimalCfg.programs.oxide-code.defaultSkills.enable
          && findPackage "ox" minimalCfg == stubOx
          && minimalCfg.xdg.configFile ? "ox/config.toml"
          && minimalCfg.xdg.dataFile ? "ox/skills"
          && !(minimalCfg.xdg.configFile ? "ox/models.toml")
          && !(minimalCfg.xdg.configFile ? "ox/mcp.toml")
          && minimalCfg.agents.resolved.configDirs.ox == "${minimalCfg.xdg.configHome}/ox";
      }
      {
        name = "agentMemory MCP preset is excluded from ox/mcp.toml only when defaultPlugins.memory is enabled";
        ok =
          lib.elem "agentMemory" agentMemoryMcpCfg.agents.resolved.mcp.enabledServerNames
          && !(agentMemoryMcpCfg.xdg.configFile ? "ox/mcp.toml")
          && agentMemoryMcpFallbackCfg.xdg.configFile ? "ox/mcp.toml";
      }
      {
        name = "shared skills install into ox/skills as non-recursive links";
        ok =
          skillsCfg.xdg.configFile ? "ox/skills/sample"
          && skillsCfg.xdg.configFile."ox/skills/sample".source == sampleSkill
          && !skillsCfg.xdg.configFile."ox/skills/sample".recursive;
      }

      # --------------------------------------------------------------------------------------------
      # Providers and MCP
      # --------------------------------------------------------------------------------------------
      {
        name = "distinct provider caCertFile paths evaluate cleanly without CA conflict";
        ok = multiCaCfg.xdg.configFile ? "ox/config.toml" && multiCaCfg.xdg.configFile ? "ox/models.toml";
      }
      {
        name = "provider without baseUrl or matching apiUrls throws when generating config.toml";
        ok = throws missingBaseUrlCfg.xdg.configFile."ox/config.toml".source;
      }
      {
        name = "MCP display names that are empty or contain __ or : throw when generating mcp.toml";
        ok =
          throws (invalidMcpNameCfg "").xdg.configFile."ox/mcp.toml".source
          && throws (invalidMcpNameCfg "bad__name").xdg.configFile."ox/mcp.toml".source
          && throws (invalidMcpNameCfg "bad:name").xdg.configFile."ox/mcp.toml".source;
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
      modelsToml = combinedCfg.xdg.configFile."ox/models.toml".source;
      mcpToml = combinedCfg.xdg.configFile."ox/mcp.toml".source;
      localMcpCommand = combinedCfg.agents.resolved.mcp.servers.local.command;
      multiCaConfigToml = multiCaCfg.xdg.configFile."ox/config.toml".source;
    };
  };
}
