# ==================================================================================================
# Shared Models, Providers, and Profiles Module
# ==================================================================================================

{
  agentsLib,
  devkitLib,
  nuModules,
  scriptsDir,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents;
  dk = devkitLib.mkLib pkgs;

  # ------------------------------------------------------------------------------------------------
  # Submodule types
  # ------------------------------------------------------------------------------------------------
  channelSubmodule = lib.types.submodule {
    freeformType = lib.types.attrsOf lib.types.anything;
    options = {
      family = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Model family served on this provider channel";
      };

      nativeWebSearch = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether this channel supports native web search";
      };
    };
  };

  providerSubmodule = lib.types.submodule {
    options = {
      baseUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Default base URL for this provider";
      };

      apiUrls = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Per-API endpoint URLs (e.g. anthropic-messages, openai-responses)";
      };

      apiKeyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Runtime file path containing the default API key";
      };

      clientApiKeyFiles = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Per-client runtime API key file paths overriding apiKeyFile";
      };

      caCertFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Runtime file path to a custom CA certificate bundle";
      };

      extraHeaders = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Extra HTTP headers sent to this provider";
      };

      extraEnv = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Extra static environment variables exported for this provider";
      };

      channels = lib.mkOption {
        type = lib.types.attrsOf channelSubmodule;
        default = { };
        description = "Provider channels and their capabilities";
      };
    };
  };

  profileSubmodule = lib.types.submodule {
    options = {
      provider = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Provider name from agents.providers, or null for an official subscription";
      };

      oauthTokenFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Runtime file path containing an OAuth token for subscription auth";
      };

      family = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Model family selected by this profile";
      };

      channel = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Explicit provider channel pinned for this profile";
      };

      defaultsKey = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Override key in modelCatalog.defaults used to look up tier models";
      };

      nativeWebSearch = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = "Override whether native web search is enabled for this profile";
      };

      clients = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional allowlist of assistant names that receive this profile";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Resolved catalog and profile helpers
  # ------------------------------------------------------------------------------------------------
  modelCatalog = agentsLib.models.extendCatalog {
    models = cfg.models.catalog;
    inherit (cfg.models) defaults;
  };

  resolvedModelCatalog = modelCatalog // {
    models = lib.mapAttrs (
      _: model:
      model
      // lib.optionalAttrs (model ? channelCost) {
        channelBilledCost = lib.recursiveUpdate model.channelCost (model.channelBilledCost or { });
      }
    ) modelCatalog.models;
  };

  resolvedWorkloadPolicy = lib.recursiveUpdate agentsLib.models.workloadPolicy cfg.models.workloadPolicy;
  resolvedFamilyApis = agentsLib.models.familyApis // cfg.models.familyApis;

  profileResolver = agentsLib.profiles.mkResolver {
    modelCatalog = resolvedModelCatalog;
    workloadPolicy = resolvedWorkloadPolicy;
    familyApis = resolvedFamilyApis;
    inherit (cfg) providers;
  };

  resolveProfiles =
    {
      predicate ? null,
      ...
    }@args:
    profileResolver.resolveProfiles (
      {
        profiles = if predicate != null then lib.filterAttrs predicate cfg.profiles else cfg.profiles;
      }
      // builtins.removeAttrs args [ "predicate" ]
    );

  anthropicProfiles = import ./anthropic.nix {
    inherit lib agentsLib;
    inherit (cfg) providers;
  };

  mkProfileSwitch = import ./switch.nix {
    inherit
      pkgs
      lib
      dk
      scriptsDir
      nuModules
      ;
  };
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents = {
    models = {
      catalog = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
        default = { };
        description = ''
          Model definitions recursively merged onto the built-in catalog. Set channelCost to
          reference rates in USD per million tokens. channelBilledCost defaults to those rates
          and accepts overrides by channel and rate field.

          The flake's lib.models.localCatalog exports optional local models. Set this option to
          its models and agents.models.defaults.local to its defaults.local.
        '';
      };

      defaults = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Per-family tier defaults and prose model merged onto the built-in defaults";
      };

      workloadPolicy = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf lib.types.str);
        default = { };
        description = "Per-family effort levels per tier merged onto the built-in workload policy";
      };

      familyApis = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Per-family default wire APIs merged onto the built-in family APIs";
      };
    };

    providers = lib.mkOption {
      type = lib.types.attrsOf providerSubmodule;
      default = { };
      description = "Model providers referenced by authentication profiles";
    };

    profiles = lib.mkOption {
      type = lib.types.attrsOf profileSubmodule;
      default = { };
      description = "Authentication and model-routing profiles shared across assistants";
    };

    resolved = {
      modelCatalog = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        readOnly = true;
        description = "Resolved model catalog combining built-in and user model definitions";
      };

      workloadPolicy = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf lib.types.str);
        readOnly = true;
        description = "Resolved per-family effort levels for each workload tier";
      };

      resolveProfiles = lib.mkOption {
        type = lib.types.anything;
        internal = true;
        readOnly = true;
      };

      anthropicProfiles = lib.mkOption {
        type = lib.types.anything;
        internal = true;
        readOnly = true;
      };

      mkProfileSwitch = lib.mkOption {
        type = lib.types.anything;
        internal = true;
        readOnly = true;
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.resolved = {
    modelCatalog = resolvedModelCatalog;
    workloadPolicy = resolvedWorkloadPolicy;
    inherit
      resolveProfiles
      anthropicProfiles
      mkProfileSwitch
      ;
  };
}
