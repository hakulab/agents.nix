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
  customOx = mkStub "ox";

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

  proxyCfg = evalOx {
    agents.proxy = {
      enable = true;
      url = "https://proxy.example.test";
      noProxy = [ "direct.example.test" ];
    };
  };

  customPackageProxyCfg = evalOx {
    agents.proxy = {
      enable = true;
      url = "https://proxy.example.test";
    };

    programs.oxide-code.package = customOx;
  };

  combinedCfg = evalOxWith [
    homeManagerModules.agent-memory
    homeManagerModules.workmux
    {
      agents = lib.recursiveUpdate gatewayAgents {
        models.catalog.claude-opus-5-5 = {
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

        profiles.work-google = {
          provider = "my-gateway";
          family = "gemini";
          channel = "google";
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

  proxyStandaloneAcpCfg = evalAcpWith [
    homeManagerModules.oxide-code
    {
      agents = {
        acp.oxideCodeAdapter.enable = true;
        proxy = {
          enable = true;
          url = "https://proxy.example.test";
          noProxy = [ "direct.example.test" ];
        };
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

  profileDir = cfg: name: cfg.home.file."${cfg.xdg.stateHome}/oxide-code/profiles/${name}.d".source;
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
          !(minimalCfg.xdg.configFile ? "ox/models.toml")
          && !(combinedCfg.xdg.configFile ? "ox/models.toml")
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
      # Profiles and switcher
      # --------------------------------------------------------------------------------------------
      {
        name = "openai-codex native profile is enabled by default and wired through ox-switch";
        ok =
          minimalCfg.agents.oxide-code.auth.defaultProfile == "openai-codex"
          && minimalCfg.agents.resolved.clientProfiles.oxide-code ? openai-codex
          && findPackage "ox-switch" minimalCfg != null
          && minimalCfg.xdg.configFile ? "ox/config.d/90-active-profile.toml"
          && minimalCfg.xdg.configFile ? "ox/profiles";
      }

      # --------------------------------------------------------------------------------------------
      # Providers and MCP
      # --------------------------------------------------------------------------------------------
      {
        name = "provider without baseUrl or matching apiUrls throws when generating config.toml";
        ok = throws missingBaseUrlCfg.xdg.configFile."ox/config.toml".source;
      }
      {
        name = "MCP display names that are empty, contain __ or :, or end in _ throw when generating config.toml";
        ok =
          throws (invalidMcpNameCfg "").xdg.configFile."ox/config.toml".source
          && throws (invalidMcpNameCfg "bad__name").xdg.configFile."ox/config.toml".source
          && throws (invalidMcpNameCfg "bad:name").xdg.configFile."ox/config.toml".source
          && throws (invalidMcpNameCfg "bad_").xdg.configFile."ox/config.toml".source;
      }

      # --------------------------------------------------------------------------------------------
      # Package and proxy wrapper
      # --------------------------------------------------------------------------------------------
      {
        name = "bare ox default stays unwrapped without proxy and wraps with agents.proxy when enabled";
        ok =
          let
            basePkg = minimalCfg.programs.oxide-code.package;
            wrappedPkg = proxyCfg.programs.oxide-code.package;
            postBuild = builtins.unsafeDiscardStringContext (wrappedPkg.postBuild or "");
            baseExe = builtins.unsafeDiscardStringContext (lib.getExe' basePkg "ox");
          in
          basePkg.pname or null == "ox"
          && basePkg != stubOx
          && !(basePkg ? postBuild)
          && wrappedPkg != basePkg
          && (wrappedPkg.meta.mainProgram or null) == "ox"
          && lib.hasInfix baseExe postBuild
          && lib.hasInfix "https://proxy.example.test" postBuild
          && lib.hasInfix "direct.example.test" postBuild;
      }
      {
        name = "explicit programs.oxide-code.package overrides default proxy wrapping";
        ok = customPackageProxyCfg.programs.oxide-code.package == customOx;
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
          && findPackage "ox" acpEnabledCfg == acpEnabledCfg.programs.oxide-code.package
          && lib.count (pkg: (pkg.meta.mainProgram or null) == "ox") acpEnabledCfg.home.packages == 1;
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
            expected = "auth.defaultProfile 'missing-profile' is not an enabled profile";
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
      localMcpCommand = combinedCfg.agents.resolved.mcp.servers.local.command;
      multiCaConfigToml = multiCaCfg.xdg.configFile."ox/config.toml".source;
      oxSwitch = lib.getExe (findPackage "ox-switch" combinedCfg);
      standaloneProxyWrapper = "${findPackage "ox" proxyStandaloneAcpCfg}/bin/ox";
      profileBundles = {
        openaiCodex = profileDir minimalCfg "openai-codex";
        workClaude = profileDir combinedCfg "work-claude";
        workGoogle = profileDir combinedCfg "work-google";
      };
      dataHome = combinedCfg.xdg.dataHome;
      minimalDataHome = minimalCfg.xdg.dataHome;
    };
  };
}
