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
    sampleSkill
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
  stubWorkmux = stubs.llm-agents.workmux;

  sharedRoles = [
    "architect"
    "debugger"
    "doc-writer"
    "implementer"
    "operator"
    "researcher"
    "reviewer"
    "tester"
    "usability-reviewer"
  ];

  workmuxSkills = [
    "coordinator"
    "merge"
    "rebase"
    "workmux"
    "worktree"
  ];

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

  profileFilesOf =
    cfg: lib.genAttrs sharedRoles (role: cfg.xdg.configFile."ox/profiles/${role}.md".source);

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

  skillsCfg = evalOx {
    agents.skills.sources.sample = sampleSkill;
  };

  workmuxEnabledCfg = evalOxWith [ homeManagerModules.workmux ];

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

  combinedCfg = evalOxWith [
    homeManagerModules.workmux
    {
      agents = lib.recursiveUpdate gatewayAgents {
        models = {
          defaults.geminiCarbon = {
            default = "gemini-4-carbon";
            flagship = "gemini-4-neon";
            standard = "gemini-4-carbon";
            mini = "gemini-4-hydrogen";
          };

          catalog.claude-opus-5-5 = {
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
        };

        providers.my-gateway = {
          clientApiKeyFiles.oxide-code = "/run/secrets/gw-ox";
          caCertFile = "/run/secrets/gw-ca.pem";
          extraHeaders.x-tenant = "acme";
        };

        profiles.work-gemini = {
          provider = "my-gateway";
          family = "gemini";
          channel = "google";
          defaultsKey = "geminiCarbon";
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
            remote = mkHttpMcp "Remote" "https://mcp.example.test/mcp";
            secureRemote = mkHttpMcp "SecureRemote" "https://secure.example.test/mcp" // {
              headers = {
                X-Custom = "demo";
              };
              headerFiles = {
                X-Secret = "/run/secrets/mcp-header";
              };
              bearerTokenFile = "/run/secrets/mcp-bearer";
              authCommand = [
                "example-auth"
                "--token"
              ];
              extraCaCerts = [ "/run/secrets/mcp-ca.pem" ];
              noProxy = true;
              startupTimeout = 45;
            };
            excluded = mkHttpMcp "Excluded" "https://excluded.example.test/mcp";
          };
        };

        oxide-code.auth.defaultProfile = "work-claude";

        roles.definitions.implementer.oxide-code = {
          tools = [
            "read"
            "edit"
          ];
          skills = [ "git-workflow" ];
          maxTurns = 25;
        };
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
          && minimalCfg.xdg.configFile ? "ox/guard.toml"
          && minimalCfg.xdg.configFile ? "ox/AGENTS.md"
          && minimalCfg.agents.resolved.instructions != ""
          && minimalCfg.xdg.configFile."ox/AGENTS.md".text == minimalCfg.agents.resolved.instructions
          && minimalCfg.xdg.dataFile ? "ox/skills"
          && minimalCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-auto-format"
          && !(minimalCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-comment-gate")
          && !(minimalCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-workmux-prompt-wait")
          && !(minimalCfg.xdg.configFile ? "ox/models.toml")
          && !(minimalCfg.xdg.configFile ? "ox/mcp.toml")
          && minimalCfg.agents.resolved.configDirs.ox == "${minimalCfg.xdg.configHome}/ox";
      }
      {
        name = "ox/AGENTS.md is omitted when instructions are disabled and extraSections is empty";
        ok = !(noInstructionsCfg.xdg.configFile ? "ox/AGENTS.md");
      }
      {
        name = "all 9 shared subagent profiles and enabled hook dataFiles are installed";
        ok =
          lib.all (role: minimalCfg.xdg.configFile ? "ox/profiles/${role}.md") sharedRoles
          && lib.all (role: combinedCfg.xdg.configFile ? "ox/profiles/${role}.md") sharedRoles
          && combinedCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-auto-format"
          && combinedCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-comment-gate"
          && combinedCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-workmux-prompt-wait";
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
      {
        name = "workmux skills and PromptWait hook install only when workmux is enabled";
        ok =
          workmuxEnabledCfg.agents.workmux.enable
          && workmuxEnabledCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-workmux-prompt-wait"
          && lib.all (
            skill:
            workmuxEnabledCfg.xdg.configFile ? "ox/skills/${skill}"
            &&
              workmuxEnabledCfg.xdg.configFile."ox/skills/${skill}".source
              == "${stubWorkmux}/share/skills/workmux/${skill}"
          ) workmuxSkills
          && !workmuxDisabledCfg.agents.workmux.enable
          && !(workmuxDisabledCfg.xdg.dataFile ? "agents-nix/hooks/oxide-code-workmux-prompt-wait")
          && lib.all (skill: !(workmuxDisabledCfg.xdg.configFile ? "ox/skills/${skill}")) workmuxSkills;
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
      minimalConfigToml = minimalCfg.xdg.configFile."ox/config.toml".source;
      workmuxDisabledConfigToml = workmuxDisabledCfg.xdg.configFile."ox/config.toml".source;
      guardToml = combinedCfg.xdg.configFile."ox/guard.toml".source;
      minimalGuardToml = minimalCfg.xdg.configFile."ox/guard.toml".source;
      modelsToml = combinedCfg.xdg.configFile."ox/models.toml".source;
      mcpToml = combinedCfg.xdg.configFile."ox/mcp.toml".source;
      localMcpCommand = combinedCfg.agents.resolved.mcp.servers.local.command;
      multiCaConfigToml = multiCaCfg.xdg.configFile."ox/config.toml".source;
      profiles = profileFilesOf combinedCfg;
      minimalProfiles = profileFilesOf minimalCfg;
      dataHome = combinedCfg.xdg.dataHome;
      minimalDataHome = minimalCfg.xdg.dataHome;
    };
  };
}
