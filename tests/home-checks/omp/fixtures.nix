# ==================================================================================================
# OMP Home Manager Fixtures
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness) evalHomeWith;

  stubOmp = pkgs.writeShellScriptBin "omp" ''
    set -euo pipefail
    printf '%s\n' "$@"
  '';

  findPackageNamed =
    name: packages: lib.findFirst (pkg: (pkg.meta.mainProgram or pkg.name) == name) null packages;

  # ------------------------------------------------------------------------------------------------
  # Core fixtures
  # ------------------------------------------------------------------------------------------------
  combinedCfg =
    evalHomeWith
      [
        homeManagerModules.shared
        homeManagerModules.omp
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

  filteredProfilesCfg = evalHomeWith [ homeManagerModules.omp ] (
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
  namespaceCfg =
    primaryName: secondaryName: disabledServers:
    evalHomeWith [ homeManagerModules.omp ] {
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

  invalidDefaultCfg = evalHomeWith [ homeManagerModules.omp ] {
    agents = {
      browser.chromiumPackage = null;
      omp = {
        enable = true;
        package = stubOmp;
        auth.defaultProfile = "missing-profile";
      };
    };
  };

  conflictingCaCfg = evalHomeWith [ homeManagerModules.omp ] {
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

  missingMcpServerCfg = evalHomeWith [ homeManagerModules.omp ] {
    agents.omp = {
      enable = true;
      package = stubOmp;
      mcp.enabledServers = [ "unknown" ];
    };
  };

  missingBaseUrlCfg = evalHomeWith [ homeManagerModules.omp ] {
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
{
  inherit
    findPackageNamed
    combinedCfg
    filteredProfilesCfg
    namespaceCfg
    invalidDefaultCfg
    conflictingCaCfg
    missingMcpServerCfg
    missingBaseUrlCfg
    mcpConfig
    ;
}
