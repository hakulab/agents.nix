# ==================================================================================================
# OMP Home Manager Checks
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
    throws
    ;
  inherit (harness.fixtures) conflictingCaAgents mkHttpMcp;

  # ------------------------------------------------------------------------------------------------
  # Helpers
  # ------------------------------------------------------------------------------------------------
  stubOmp = pkgs.writeShellScriptBin "omp" ''
    set -euo pipefail
    printf '%s\n' "$@"
  '';

  ompBase = {
    agents = {
      browser.chromiumPackage = null;
      omp = {
        enable = true;
        package = stubOmp;
      };
    };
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
  combinedCfg = evalOmp {
    agents = {
      models.catalog = {
        claude-opus-5-5.channelId.anthropic = "gw/claude-opus-5-5";
        claude-sonnet-5-5.channelId.anthropic = "gw/claude-sonnet-5-5";
        claude-haiku-5-5.channelId.anthropic = "gw/claude-haiku-5-5";
        gemini-4-neon.channelId.google = "google/gemini-4-neon";
      };

      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiUrls = {
          anthropic-messages = "https://gw.example.test/anthropic";
          openai-responses = "https://gw.example.test/openai";
        };
        apiKeyFile = "/run/secrets/gw-default";
        clientApiKeyFiles.omp = "/run/secrets/gw-omp";
        channels = {
          anthropic = {
            family = "claude";
            nativeWebSearch = false;
          };
          google = {
            family = "gemini";
            nativeWebSearch = false;
          };
        };
      };

      profiles.work-claude = {
        provider = "my-gateway";
        family = "claude";
        channel = "anthropic";
        clients = [ "omp" ];
      };

      omp.auth.defaultProfile = "work-claude";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Negative fixtures
  # ------------------------------------------------------------------------------------------------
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

  missingBaseUrlCfg = evalOmp {
    agents = {
      providers.no-url = { };
      profiles.gw-gpt = {
        provider = "no-url";
        family = "gpt";
      };
    };
  };

  mcpConfig = cfg: cfg.home.file.".omp/agent/mcp.json".source.value;
  stateDir = "${combinedCfg.xdg.stateHome}/omp";
in
{
  home-omp = check "home-omp" (
    [
      # --------------------------------------------------------------------------------------------
      # MCP
      # --------------------------------------------------------------------------------------------
      {
        name = "OMP rejects selected servers that normalize to the same namespace";
        ok =
          throws (mcpConfig (namespaceCfg "Team-API" "team_api" [ ]))
          && throws (mcpConfig (namespaceCfg "---" "Server" [ ]))
          && throws (mcpConfig (namespaceCfg "Key" "Key" [ ]));
      }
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

      # --------------------------------------------------------------------------------------------
      # Profiles and activation
      # --------------------------------------------------------------------------------------------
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
      modelsActivation = combinedCfg.home.activation.ompModelsYaml.data;
      ompWrapper = "${findPackage "omp" combinedCfg}/bin/omp";
      ompSwitch = "${findPackage "omp-switch" combinedCfg}/bin/omp-switch";
    };
  };
}
