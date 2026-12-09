# ==================================================================================================
# Antigravity CLI Home Manager Checks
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
    homeDirectory
    mkArtifactCheck
    mkEval
    mkStub
    ;
  inherit (harness.fixtures) mkHttpMcp uniformDefaults;

  # ------------------------------------------------------------------------------------------------
  # Helpers
  # ------------------------------------------------------------------------------------------------
  stubAgy = pkgs.writeShellScriptBin "agy" ''
    printf '%s\n' \
      "''${HTTPS_PROXY-}" \
      "''${NO_PROXY-}" \
      "''${GEMINI_API_KEY-}" \
      "''${GOOGLE_GEMINI_BASE_URL-}" \
      "''${AGY_ADC_AUTH-}" \
      "$@"
  '';

  stubGemini = mkStub "gemini-cli";
  stubWorkmux = mkStub "workmux";

  fixtureKey = "${pkgs.writeText "agy-fixture-key" "fixture-key\n"}";
  explicitExecutable = "/fixtures/local/bin/agy";

  evalAgy =
    cfg:
    mkEval {
      modules = [
        homeManagerModules.agy
        cfg
      ];
    };

  evalAcpWith =
    modules:
    mkEval {
      modules = [ homeManagerModules.acp ] ++ modules;
      baseConfig.agents.acp.enable = true;
    };

  acpConfig = cfg: cfg.home.file.".acpx/config.json".source;

  # ------------------------------------------------------------------------------------------------
  # Managed configuration
  # ------------------------------------------------------------------------------------------------
  managedConfig = {
    agents = {
      agy = {
        enable = true;
        package = stubAgy;
        auth.defaultProfile = "official";
        desktop.enable = true;
      };

      roles.definitions.researcher.agy = {
        mainAgent = true;
        inheritCustomizations = false;
        tools = [ "read_file" ];
      };

      models = {
        defaults = {
          gemini.default = "gemini-4-hydrogen";
          native-api = uniformDefaults "gemini-4-neon";
        };

        workloadPolicy.gemini.default = "medium";
        catalog.gemini-4-hydrogen.channelId.google = "gemini/gemini-4-hydrogen";
      };

      proxy = {
        enable = true;
        url = "https://proxy.example.test";
        noProxy = [ "direct.example.test" ];
      };

      mcp = {
        disabledServers = [ "hidden" ];
        servers = {
          local = {
            displayName = "Local";
            command = [ "example-mcp" ];
            envFiles.MCP_TOKEN = "/run/secrets/mcp-token";
            permissions.allowTools = [ "read_item" ];
          };

          remote = mkHttpMcp "Remote" "https://example.test/mcp";

          hidden = {
            displayName = "Hidden";
            command = [ "example-mcp" ];
            permissions.allowTools = [ "read_item" ];
          };
        };
      };

      providers = {
        studio = {
          apiKeyFile = "/fixtures/ignored-key";
          clientApiKeyFiles.agy = fixtureKey;
          apiUrls.gemini = "https://gemini.example.test";
        };

        gateway = {
          apiUrls.openai-responses = "https://gateway.example.test/v1";
          apiKeyFile = fixtureKey;
        };

        missing-studio = {
          apiKeyFile = "/fixtures/missing-key";
          apiUrls.gemini = "https://gemini.example.test";
        };
      };

      profiles = {
        ai-studio = {
          provider = "studio";
          family = "gemini";
          defaultsKey = "native-api";
        };

        gateway = {
          provider = "gateway";
          family = "gemini";
        };

        missing-key = {
          provider = "missing-studio";
          family = "gemini";
        };

        official-token = {
          family = "gemini";
          oauthTokenFile = "/fixtures/oauth-token";
        };
      };
    };
  };

  managedCfg = evalAcpWith [
    homeManagerModules.agy
    managedConfig
  ];

  # ------------------------------------------------------------------------------------------------
  # Switched profile wrappers
  # ------------------------------------------------------------------------------------------------
  mkProfileWrapper =
    name: extraCfg:
    let
      profile = managedCfg.home.file."${managedCfg.xdg.stateHome}/agy/profiles/${name}.env.sh".source;
      state = pkgs.linkFarm "agy-active-${name}-profile" {
        "agy/active-profile" = profile;
      };
      cfg = mkEval {
        modules = [
          homeManagerModules.agy
          extraCfg
          {
            xdg.stateHome = builtins.unsafeDiscardStringContext "${state}";
            agents.agy = {
              enable = lib.mkDefault true;
              package = lib.mkDefault stubAgy;
            };
          }
        ];
      };
    in
    {
      inherit state;
      wrapper = "${cfg.programs.antigravity-cli.package}/bin/agy";
    };

  officialProfile = mkProfileWrapper "official" managedConfig;
  apiProfile = mkProfileWrapper "ai-studio" { };
  missingKeyProfile = mkProfileWrapper "missing-key" { };

  # ------------------------------------------------------------------------------------------------
  # ACP variants
  # ------------------------------------------------------------------------------------------------
  optedOutCfg = evalAcpWith [
    homeManagerModules.agy
    {
      agents.agy = {
        enable = true;
        package = stubAgy;
        desktop.enable = false;
      };

      agents.acp.agyAdapter.enable = false;
    }
  ];

  fallbackCfg = evalAcpWith [
    {
      agents.acp.agyAdapter = {
        enable = true;
        package = stubAgy;
      };

      programs.antigravity-cli = {
        enable = true;
        package = stubGemini;
      };
    }
  ];

  explicitExecutableCfg = evalAcpWith [
    {
      agents.acp.agyAdapter = {
        enable = true;
        package = stubAgy;
        executable = explicitExecutable;
      };
    }
  ];

  # ------------------------------------------------------------------------------------------------
  # Statusline and Workmux
  # ------------------------------------------------------------------------------------------------
  customStatuslineModelCfg = evalAgy {
    agents.agy = {
      enable = true;
      package = stubAgy;
    };

    programs.statusline.settings.models.custom = "Custom";
  };

  hooksWorkmuxCfg = mkEval {
    modules = [
      homeManagerModules.agy
      homeManagerModules.workmux
      {
        agents = {
          agy = {
            enable = true;
            package = stubAgy;
          };

          workmux = {
            enable = true;
            package = stubWorkmux;
          };

          modelCall = {
            enable = true;
            baseUrl = "https://gateway.example.test/v1";
          };

          instructions.extraSections = "Project guidance.";
        };
      }
    ];
  };
in
{
  home-agy = check "home-agy" (
    [
      # --------------------------------------------------------------------------------------------
      # MCP and profiles
      # --------------------------------------------------------------------------------------------
      {
        name = "agy uses the runtime MCP wrapper, omits disabled servers, and selects native Gemini profiles";
        ok =
          let
            agyProfiles = builtins.attrNames managedCfg.agents.resolved.clientProfiles.agy;
          in
          managedCfg.programs.antigravity-cli.mcpServers == {
            Local.command = managedCfg.agents.resolved.mcp.servers.local.command;
            Remote.url = "https://example.test/mcp";
          }
          &&
            agyProfiles == [
              "ai-studio"
              "missing-key"
              "official"
            ]
          && !(managedCfg.home.file ? ".gemini/antigravity-cli/settings.json");
      }

      # --------------------------------------------------------------------------------------------
      # Subagents
      # --------------------------------------------------------------------------------------------
      {
        name = "agy renders selected subagents with native model tiers and read-only tools";
        ok =
          let
            agyConfigDir = "${homeDirectory}/.gemini/config";
            researcher = managedCfg.home.file."${agyConfigDir}/agents/researcher.md".text;
            reviewer = managedCfg.home.file."${agyConfigDir}/agents/reviewer.md".text;
            defaultResearcher = optedOutCfg.home.file."${agyConfigDir}/agents/researcher.md".text;
            defaultImplementer = optedOutCfg.home.file."${agyConfigDir}/agents/implementer.md".text;

            expectedReviewerFrontmatter = lib.trim ''
              mainAgent: false
              model: pro
              excludeDefaultComponents: true
              inheritMcp: false
            '';

            expectedResearcherFrontmatter = lib.trim ''
              mainAgent: true
              model: inherit
              excludeDefaultComponents: true
              inheritCustomizations: false
              inheritMcp: false
            '';
          in
          lib.hasInfix expectedReviewerFrontmatter reviewer
          && lib.hasInfix ''tools: ["read_file","search_web"]'' reviewer
          && lib.hasInfix expectedResearcherFrontmatter researcher
          && lib.hasInfix ''tools: ["read_file"]'' researcher
          && lib.hasInfix managedCfg.agents.resolved.agentRoles.reviewer.prompt reviewer
          && lib.hasInfix "model: flash\n" defaultResearcher
          && lib.hasInfix ''tools: ["read_file","edit_file","write_file","run_command","manage_task","search_web"]'' defaultImplementer;
      }

      # --------------------------------------------------------------------------------------------
      # Hooks and instructions
      # --------------------------------------------------------------------------------------------
      {
        name = "workmux installs agy status hooks and AGENTS.md includes shared instructions";
        ok =
          let
            hooksJson = hooksWorkmuxCfg.home.file.".gemini/config/hooks.json".source.value;
            workmuxGroup = hooksJson.workmux;
            firstCmd = entries: (builtins.head entries).command;
            agentsMd = hooksWorkmuxCfg.home.file.".gemini/AGENTS.md".text;
            stopHooks = hooksJson.agents-nix.Stop;
            completenessHook = lib.findFirst (
              h: lib.hasSuffix "/agy-completeness" (h.command or "")
            ) null stopHooks;
          in
          managedCfg.home.file ? ".gemini/config/hooks.json"
          && managedCfg.xdg.dataFile ? "agents-nix/hooks/agy-auto-format"
          && !(managedCfg.xdg.dataFile ? "agents-nix/hooks/agy-completeness")
          && hooksWorkmuxCfg.home.file ? ".gemini/config/hooks.json"
          && hooksWorkmuxCfg.xdg.dataFile ? "agents-nix/hooks/agy-comment-gate"
          && hooksWorkmuxCfg.xdg.dataFile ? "agents-nix/hooks/agy-completeness"
          && completenessHook != null
          && completenessHook.type == "command"
          && builtins.isInt completenessHook.timeout
          && !(completenessHook ? hooks)
          && lib.all (h: !(h ? hooks)) stopHooks
          && lib.hasInfix "workmux register-agent" (firstCmd workmuxGroup.SessionStart)
          && lib.hasInfix "printf '{}'" (firstCmd workmuxGroup.SessionStart)
          && lib.hasInfix "workmux set-window-status working" (firstCmd workmuxGroup.PreInvocation)
          && lib.hasInfix "workmux set-window-status done" (firstCmd workmuxGroup.Stop)
          && lib.hasInfix "Project guidance." agentsMd;
      }

      # --------------------------------------------------------------------------------------------
      # Statusline
      # --------------------------------------------------------------------------------------------
      {
        name = "agy enables statusline with catalog models by default";
        ok =
          let
            models = managedCfg.programs.statusline.settings.models;
            expectedName = managedCfg.agents.resolved.modelCatalog.models.gemini-4-hydrogen.name;
          in
          managedCfg.programs.statusline.enable
          && models.gemini-4-hydrogen == expectedName
          && models."gemini/gemini-4-hydrogen" == expectedName;
      }
      {
        name = "setting custom statusline models alongside agy preserves catalog entries";
        ok =
          let
            models = customStatuslineModelCfg.programs.statusline.settings.models;
            catalog = customStatuslineModelCfg.agents.resolved.modelCatalog.models;
          in
          models.custom == "Custom" && models.gemini-4-neon == catalog.gemini-4-neon.name;
      }

      # --------------------------------------------------------------------------------------------
      # Desktop activation
      # --------------------------------------------------------------------------------------------
      {
        name = "agy desktop activation is wired when enabled and omitted when disabled";
        ok =
          managedCfg.home.activation ? agyMutableConfig && !(optedOutCfg.home.activation ? agyMutableConfig);
      }
    ]
    ++
      assertionChecks
        {
          modules = [ homeManagerModules.agy ];
          baseConfig.agents.agy = {
            enable = true;
            package = stubAgy;
          };
        }
        [
          {
            name = "agy rejects provider extraHeaders with an eval-time assertion";
            config.agents = {
              providers.studio = {
                apiKeyFile = fixtureKey;
                apiUrls.gemini = "https://gemini.example.test";
                extraHeaders.X-Test = "1";
              };
              profiles.ai-studio = {
                provider = "studio";
                family = "gemini";
              };
            };
            expected = "provider extraHeaders is not supported for profile(s): ai-studio";
          }
        ]
  );

  home-agy-artifacts = mkArtifactCheck {
    name = "agy";
    script = ./check-artifacts.nu;

    artifacts = {
      inherit explicitExecutable fixtureKey;
      profileAgy = "${managedCfg.home.profileDirectory}/bin/agy";
      instructionsPath = "${managedCfg.xdg.dataHome}/agents-nix/instructions";
      managedAcp = acpConfig managedCfg;
      fallbackAcp = acpConfig fallbackCfg;
      explicitAcp = acpConfig explicitExecutableCfg;
      optOutAcp = acpConfig optedOutCfg;
      managedWrapper = officialProfile.wrapper;
      fallbackWrapper = "${findPackage "agy" fallbackCfg}/bin/agy";
      apiWrapper = apiProfile.wrapper;
      missingKeyWrapper = missingKeyProfile.wrapper;
    };

    buildInputs = [
      officialProfile.state
      apiProfile.state
      missingKeyProfile.state
    ];
  };
}
