# ==================================================================================================
# OMP Home Manager Module Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  homeModules,
}:

let
  inherit (harness)
    check
    throws
    evalHomeWith
    mkStub
    ;

  stubOmp = mkStub "omp";

  findPackageNamed =
    name: packages: lib.findFirst (pkg: (pkg.meta.mainProgram or pkg.name) == name) null packages;

  # ------------------------------------------------------------------------------------------------
  # Fixtures
  # ------------------------------------------------------------------------------------------------
  combinedCfg =
    evalHomeWith
      [
        homeModules.shared
        homeModules.omp
      ]
      {
        agents = {
          browser.chromiumPackage = null;

          models.catalog = {
            "claude-opus-5-5".channelId.anthropic = "gw/claude-opus-5-5";
            "claude-sonnet-5-5".channelId.anthropic = "gw/claude-sonnet-5-5";
            "claude-haiku-5-5".channelId.anthropic = "gw/claude-haiku-5-5";
            "gemini-4-neon".channelId.google = "google/gemini-4-neon";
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

          omp = {
            enable = true;
            package = stubOmp;
            auth.defaultProfile = "work-claude";
          };
        };
      };

  filteredProfilesCfg = evalHomeWith [ homeModules.omp ] (
    { config, ... }:
    {
      agents = {
        browser.chromiumPackage = null;

        providers.my-gateway = {
          baseUrl = "https://gw.example.test";
          apiKeyFile = "/run/secrets/gw-key";
        };

        profiles.gw-gpt = {
          provider = "my-gateway";
          family = "gpt";
        };

        omp = {
          enable = true;
          package = stubOmp;
          auth = {
            enabledProfiles = [ "official" ];
            defaultProfile =
              if config.agents.resolved.clientProfiles.omp ? gw-gpt then "gw-gpt" else "official";
          };
        };
      };
    }
  );

  # ------------------------------------------------------------------------------------------------
  # MCP guard and negative assertion fixtures
  # ------------------------------------------------------------------------------------------------
  longMcpToolCfg =
    mcp:
    evalHomeWith [ homeModules.omp ] {
      agents = {
        browser.chromiumPackage = null;
        mcp = {
          presets.github.enable = true;
          servers.github.permissions.gateTools = [
            {
              tool = "this_mcp_tool_name_is_intentionally_longer_than_sixty_four_characters";
              reason = "test";
            }
          ];
        };
        omp = {
          enable = true;
          package = stubOmp;
          inherit mcp;
        };
      };
    };

  namespaceCfg =
    primaryName: secondaryName: disabledServers:
    evalHomeWith [ homeModules.omp ] {
      agents = {
        mcp.servers = {
          primary = {
            type = "http";
            displayName = primaryName;
            url = "https://primary.example.test/mcp";
          };

          secondary = {
            type = "http";
            displayName = secondaryName;
            url = "https://secondary.example.test/mcp";
          };
        };

        omp = {
          enable = true;
          package = stubOmp;
          mcp.disabledServers = disabledServers;
        };
      };
    };

  invalidDefaultCfg = evalHomeWith [ homeModules.omp ] {
    agents = {
      browser.chromiumPackage = null;
      omp = {
        enable = true;
        package = stubOmp;
        auth.defaultProfile = "missing-profile";
      };
    };
  };

  conflictingCaCfg = evalHomeWith [ homeModules.omp ] {
    agents = {
      browser.chromiumPackage = null;

      providers = {
        gw-a = {
          baseUrl = "https://a.example.test";
          caCertFile = "/run/secrets/ca-a.pem";
        };
        gw-b = {
          baseUrl = "https://b.example.test";
          caCertFile = "/run/secrets/ca-b.pem";
        };
      };

      profiles = {
        prof-a = {
          provider = "gw-a";
          family = "gpt";
        };
        prof-b = {
          provider = "gw-b";
          family = "gpt";
        };
      };

      omp = {
        enable = true;
        package = stubOmp;
      };
    };
  };

  missingMcpServerCfg = evalHomeWith [ homeModules.omp ] {
    agents.omp = {
      enable = true;
      package = stubOmp;
      mcp.enabledServers = [ "unknown" ];
    };
  };

  missingBaseUrlCfg = evalHomeWith [ homeModules.omp ] {
    agents = {
      browser.chromiumPackage = null;

      providers.no-url = { };

      profiles.gw-gpt = {
        provider = "no-url";
        family = "gpt";
      };

      omp = {
        enable = true;
        package = stubOmp;
      };
    };
  };

  mcpConfig = cfg: builtins.fromJSON cfg.home.file.".omp/agent/mcp.json".source.value;
in
check "home-omp" [
  # ------------------------------------------------------------------------------------------------
  # MCP permissions and namespace collision guards
  # ------------------------------------------------------------------------------------------------
  {
    name = "permissions guard throws on MCP tool names exceeding 64 characters";
    ok = throws (findPackageNamed "omp" (longMcpToolCfg { }).home.packages).buildCommand;
  }
  {
    name = "permissions ignore MCP tools on servers disabled for OMP";
    ok =
      let
        cfg = longMcpToolCfg { disabledServers = [ "github" ]; };
        pkg = findPackageNamed "omp" cfg.home.packages;
      in
      !(throws pkg.buildCommand);
  }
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
        "Team-API" = {
          type = "http";
          timeout = 120000;
          url = "https://primary.example.test/mcp";
        };
      };
  }

  # ------------------------------------------------------------------------------------------------
  # Profile YAML, models.yml 0600 install, and assertions
  # ------------------------------------------------------------------------------------------------
  {
    name = "generated profile YAML resolves model roles, aliases, and compaction thresholds";
    ok =
      let
        stateDir = "${combinedCfg.xdg.stateHome}/omp";
        profile =
          builtins.fromJSON
            combinedCfg.home.file."${stateDir}/profiles/work-claude.config.yml".source.value;
      in
      profile.modelRoles.flagship == "my-gateway-anthropic/gw/claude-opus-5-5:high"
      && profile.modelRoles.prose == "my-gateway-google/google/gemini-4-neon:high"
      && profile.modelRoles.plan == "@flagship"
      && profile.compaction.enabled
      && profile.compaction.modelThresholds."my-gateway-anthropic/gw/claude-opus-5-5" == 400000
      && lib.all (a: a.assertion) combinedCfg.assertions;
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
    name = "auth.enabledProfiles allowlist filters installed profile files";
    ok =
      let
        stateDir = "${filteredProfilesCfg.xdg.stateHome}/omp";
      in
      builtins.attrNames filteredProfilesCfg.agents.resolved.clientProfiles.omp == [ "official" ]
      && filteredProfilesCfg.home.file ? "${stateDir}/profiles/official.config.yml"
      && !(filteredProfilesCfg.home.file ? "${stateDir}/profiles/gw-gpt.config.yml")
      && lib.all (a: a.assertion) filteredProfilesCfg.assertions;
  }
  {
    name = "unknown MCP server in enabledServers fails settings evaluation";
    ok = throws (mcpConfig missingMcpServerCfg);
  }
  {
    name = "invalid auth.defaultProfile fails module assertion";
    ok = throws invalidDefaultCfg.assertions;
  }
  {
    name = "multiple distinct provider caCertFile paths fail module assertion";
    ok = throws conflictingCaCfg.assertions;
  }
  {
    name = "provider without baseUrl or matching apiUrls throws when generating models.yml";
    ok = throws missingBaseUrlCfg.home.activation.ompModelsYaml.data;
  }
]
