# ==================================================================================================
# OMP Home Manager Checks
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
  ompBase = {
    agents.omp.enable = true;
  };

  evalOmp =
    cfg:
    mkEval {
      modules = [
        homeManagerModules.omp
        cfg
      ];
      baseConfig = ompBase;
    };

  # ------------------------------------------------------------------------------------------------
  # Core fixtures
  # ------------------------------------------------------------------------------------------------
  defaultCfg = evalOmp { };

  combinedCfg = evalOmp {
    agents = lib.recursiveUpdate gatewayAgents {
      providers.my-gateway.clientApiKeyFiles.omp = "/run/secrets/gw-omp";
      omp.auth.defaultProfile = "work-claude";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Additional fixtures
  # ------------------------------------------------------------------------------------------------
  builtinExtraCfg = evalOmp {
    agents.profiles = {
      claude-sub = {
        provider = null;
        family = "claude";
      };

      oauth-token-sub = {
        provider = null;
        family = "claude";
        oauthTokenFile = "/run/secrets/token";
      };
    };
  };

  unsupportedBuiltinCfg =
    family:
    evalOmp {
      agents = {
        models = {
          catalog.local-test = {
            inherit family;
            apis = [ "openai-responses" ];
            autoCompactTokens = 100000;
          };

          defaults.local-test = {
            default = "local-test";
            flagship = "local-test";
            standard = "local-test";
            mini = "local-test";
          };
        };

        profiles.unsupported-sub = {
          provider = null;
          inherit family;
          defaultsKey = "local-test";
        };
      };
    };

  namespaceCfg =
    primaryName: secondaryName: disabledServers:
    evalOmp {
      agents.mcp = {
        inherit disabledServers;
        servers = {
          primary = mkHttpMcp primaryName "https://primary.example.test/mcp";
          secondary = mkHttpMcp secondaryName "https://secondary.example.test/mcp";
        };
      };
    };

  mcpConfig = cfg: cfg.home.file.".omp/agent/mcp.json".source.value;
  missingBaseUrlCfg = evalOmp { agents = missingBaseUrlAgents; };
  stateDir = "${combinedCfg.xdg.stateHome}/omp";
in
{
  home-omp = check "home-omp" (
    [
      # --------------------------------------------------------------------------------------------
      # MCP
      # --------------------------------------------------------------------------------------------
      {
        name = "disabling an OMP alias leaves the selected server in the generated MCP config";
        ok =
          (mcpConfig (namespaceCfg "Team-API" "team_api" [ "secondary" ])).mcpServers == {
            Team-API = {
              type = "http";
              timeout = 120000;
              url = "https://primary.example.test/mcp";
            };
          };
      }
      {
        name = "OMP rejects selected servers that normalize to the same namespace";
        ok =
          throws (mcpConfig (namespaceCfg "Team-API" "team_api" [ ]))
          && throws (mcpConfig (namespaceCfg "---" "Server" [ ]))
          && throws (mcpConfig (namespaceCfg "Key" "Key" [ ]));
      }

      # --------------------------------------------------------------------------------------------
      # Profiles and activation
      # --------------------------------------------------------------------------------------------
      {
        name = "zero-config OMP defaults to google-ai-ultra and generates built-in OAuth profiles";
        ok =
          defaultCfg.agents.omp.auth.defaultProfile == "google-ai-ultra"
          && defaultCfg.home.file ? "${stateDir}/profiles/google-ai-ultra.config.yml"
          && defaultCfg.home.file ? "${stateDir}/profiles/openai-codex.config.yml"
          && !(defaultCfg.home.file ? "${stateDir}/profiles/official.config.yml");
      }
      {
        name = "OMP excludes oauthTokenFile profiles and keeps user-declared built-in subscriptions";
        ok =
          builtinExtraCfg.agents.resolved.clientProfiles.omp ? claude-sub
          && !(builtinExtraCfg.agents.resolved.clientProfiles.omp ? oauth-token-sub);
      }
      {
        name = "OMP rejects built-in subscription profiles with unsupported or null families";
        ok =
          throws
            (unsupportedBuiltinCfg "local")
            .home.file."${stateDir}/profiles/unsupported-sub.config.yml".source.drvPath
          &&
            throws
              (unsupportedBuiltinCfg null)
              .home.file."${stateDir}/profiles/unsupported-sub.config.yml".source.drvPath;
      }
      {
        name = "ompModelsYaml activation installs generated models.yml with 0600 mode";
        ok =
          let
            activation = combinedCfg.home.activation.ompModelsYaml.data;
            modelsPath = lib.escapeShellArg "${combinedCfg.home.homeDirectory}/.omp/agent/models.yml";
          in
          lib.hasInfix "install -m0600" activation && lib.hasInfix modelsPath activation;
      }
      {
        name = "provider without baseUrl or matching apiUrls throws when generating models.yml";
        ok = throws missingBaseUrlCfg.home.activation.ompModelsYaml.data;
      }

      # --------------------------------------------------------------------------------------------
      # Companion modules
      # --------------------------------------------------------------------------------------------
      {
        name = "workmux and agent-memory extensions are installed for OMP";
        ok =
          combinedCfg.home.file ? ".omp/agent/extensions/workmux-status.ts"
          && combinedCfg.home.file ? ".omp/agent/extensions/agent-memory.ts";
      }
    ]
    ++
      assertionChecks
        {
          modules = [ homeManagerModules.omp ];
          baseConfig = ompBase;
        }
        [
          {
            name = "invalid auth.defaultProfile fails module assertion";
            config.agents.omp.auth.defaultProfile = "missing-profile";
            expected = "auth.defaultProfile 'missing-profile' is not an enabled profile";
          }
          {
            name = "multiple distinct provider caCertFile paths fail module assertion";
            config.agents = conflictingCaAgents "gpt";
            expected = "multiple distinct caCertFile paths";
          }
        ]
  );

  home-omp-artifacts = mkArtifactCheck {
    name = "omp";
    script = ./check-artifacts.nu;

    artifacts = {
      workClaudeProfile = combinedCfg.home.file."${stateDir}/profiles/work-claude.config.yml".source;
      googleAiUltraProfile =
        defaultCfg.home.file."${stateDir}/profiles/google-ai-ultra.config.yml".source;
      openaiCodexProfile = defaultCfg.home.file."${stateDir}/profiles/openai-codex.config.yml".source;
      claudeBuiltinProfile =
        builtinExtraCfg.home.file."${stateDir}/profiles/claude-sub.config.yml".source;
      modelsActivation = combinedCfg.home.activation.ompModelsYaml.data;
      agentMemoryExt = combinedCfg.home.file.".omp/agent/extensions/agent-memory.ts".source;
      ompWrapper = "${findPackage "omp" combinedCfg}/bin/omp";
      ompSwitch = "${findPackage "omp-switch" combinedCfg}/bin/omp-switch";
    };
  };
}
