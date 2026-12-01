# ==================================================================================================
# oxide-code Home Manager Fixtures
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness) evalHomeWith;

  stubOx = pkgs.writeShellScriptBin "ox" ''
    set -euo pipefail

    if [[ -z "''${ANTHROPIC_AUTH_TOKEN-}" ]]; then
      token_status=""
    elif [[ "''${ANTHROPIC_AUTH_TOKEN-}" == "fixture-key" ]]; then
      token_status="fixture-key"
    else
      token_status="unexpected-token"
    fi

    printf '%s\n' \
      "$token_status" \
      "''${ANTHROPIC_BASE_URL-}" \
      "''${OX_EXTRA_CA_CERTS-}" \
      "$@"
  '';

  fixtureKey = "${pkgs.writeText "ox-fixture-key" "fixture-key\n"}";

  oxPackage =
    cfg:
    lib.findFirst (
      pkg: lib.getName pkg == "ox" && (pkg.meta.priority or 0) <= 0
    ) null cfg.home.packages;

  # ------------------------------------------------------------------------------------------------
  # Core fixtures
  # ------------------------------------------------------------------------------------------------
  combinedConfig = {
    agents = {
      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiUrls = {
          anthropic-messages = "https://gw.example.test/anthropic";
          openai-responses = "https://gw.example.test/openai";
        };
        apiKeyFile = "/run/secrets/gw-default";
        clientApiKeyFiles.oxide-code = fixtureKey;
        channels.anthropic = {
          family = "claude";
          nativeWebSearch = false;
        };
      };

      profiles = {
        gw-claude = {
          provider = "my-gateway";
          family = "claude";
          channel = "anthropic";
        };

        gw-gpt = {
          provider = "my-gateway";
          family = "gpt";
        };
      };

      oxide-code = {
        enable = true;
        package = stubOx;
        auth.defaultProfile = "gw-claude";
      };
    };
  };

  combinedCfg = evalHomeWith [
    homeManagerModules.shared
    homeManagerModules.oxide-code
  ] combinedConfig;

  filteredProfilesCfg = evalHomeWith [ homeManagerModules.oxide-code ] {
    agents = {
      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiKeyFile = "/run/secrets/gw-key";
      };

      profiles.gw-claude = {
        provider = "my-gateway";
        family = "claude";
      };

      oxide-code = {
        enable = true;
        package = stubOx;
        auth.enabledProfiles = [ "official" ];
      };
    };
  };

  invalidDefaultCfg = evalHomeWith [ homeManagerModules.oxide-code ] {
    agents.oxide-code = {
      enable = true;
      package = stubOx;
      auth.defaultProfile = "missing-profile";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Runtime profile states
  # ------------------------------------------------------------------------------------------------
  officialProfile =
    combinedCfg.home.file."${combinedCfg.xdg.stateHome}/oxide-code/profiles/official.env.sh".source;

  officialState = pkgs.linkFarm "ox-active-official-profile" {
    "oxide-code/active-profile" = officialProfile;
  };

  officialAuthCfg = evalHomeWith [ homeManagerModules.oxide-code ] (
    lib.recursiveUpdate combinedConfig {
      xdg.stateHome = builtins.unsafeDiscardStringContext "${officialState}";
    }
  );

  gwProfile =
    combinedCfg.home.file."${combinedCfg.xdg.stateHome}/oxide-code/profiles/gw-claude.env.sh".source;

  gwState = pkgs.linkFarm "ox-active-gw-profile" {
    "oxide-code/active-profile" = gwProfile;
  };

  gwAuthCfg = evalHomeWith [ homeManagerModules.oxide-code ] (
    lib.recursiveUpdate combinedConfig {
      xdg.stateHome = builtins.unsafeDiscardStringContext "${gwState}";
    }
  );

  missingKeyConfig = {
    agents = {
      providers.broken = {
        baseUrl = "https://gw.example.test";
        apiKeyFile = "/fixtures/missing-ox-key";
      };

      profiles.broken = {
        provider = "broken";
        family = "claude";
      };

      oxide-code = {
        enable = true;
        package = stubOx;
        auth.defaultProfile = "broken";
      };
    };
  };

  missingKeyBaseCfg = evalHomeWith [ homeManagerModules.oxide-code ] missingKeyConfig;

  missingKeyProfile =
    missingKeyBaseCfg.home.file."${missingKeyBaseCfg.xdg.stateHome}/oxide-code/profiles/broken.env.sh".source;

  missingKeyState = pkgs.linkFarm "ox-active-missing-key-profile" {
    "oxide-code/active-profile" = missingKeyProfile;
  };

  missingKeyCfg = evalHomeWith [ homeManagerModules.oxide-code ] (
    lib.recursiveUpdate missingKeyConfig {
      xdg.stateHome = builtins.unsafeDiscardStringContext "${missingKeyState}";
    }
  );
in
{
  inherit
    oxPackage
    combinedCfg
    filteredProfilesCfg
    invalidDefaultCfg
    officialState
    officialAuthCfg
    gwState
    gwAuthCfg
    missingKeyState
    missingKeyCfg
    ;
}
