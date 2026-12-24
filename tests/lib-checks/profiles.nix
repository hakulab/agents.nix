# ==================================================================================================
# Profile Resolution Checks
# ==================================================================================================

{
  agentsLib,
  harness,
}:

let
  inherit (harness) check throws;
  inherit (harness.fixtures) uniformDefaults;

  # ------------------------------------------------------------------------------------------------
  # Catalog and provider fixtures
  # ------------------------------------------------------------------------------------------------
  claudeModel = {
    family = "claude";
    apis = [ "anthropic-messages" ];
  };

  geminiModel = {
    family = "gemini";
    apis = [
      "openai-chat-completions"
      "openai-responses"
    ];
  };

  catalog = {
    models = {
      primary = claudeModel // {
        channelId.anthropic = "route/primary";
      };
      standard = claudeModel;
      small = claudeModel // {
        channelId.anthropic = "route/small";
      };
      writer = geminiModel // {
        channelId = {
          a-unused = "unused/writer";
          google = "google/writer";
        };
      };
      alternate-writer = geminiModel // {
        channelId.google = "google/alternate-writer";
      };
      bare-writer = geminiModel;
      local-claude = claudeModel // {
        channelId.local = "local/small";
      };
      untyped-custom = {
        apis = [ "openai-chat-completions" ];
      };
    };

    defaults = {
      prose = "writer";
      claude = uniformDefaults "primary" // {
        standard = "standard";
        mini = "small";
      };
      gemini = uniformDefaults "writer";
      hybrid = uniformDefaults "writer" // {
        mini = "small";
      };
      bare-hybrid = uniformDefaults "bare-writer" // {
        standard = "standard";
        mini = "local-claude";
      };
      bare-untyped = uniformDefaults "untyped-custom";
    };
  };

  gatewayProvider = {
    baseUrl = "https://gateway.example.com";
    apiKeyFile = "/run/secrets/default-key";
    clientApiKeyFiles.claude-code = "/run/secrets/claude-key";
    channels = {
      anthropic = {
        family = "claude";
        nativeWebSearch = false;
      };
      google = {
        family = "gemini";
        nativeWebSearch = true;
      };
      local.nativeWebSearch = false;
    };
  };

  resolver = agentsLib.profiles.mkResolver {
    modelCatalog = catalog;
    providers = {
      gateway = gatewayProvider;
      direct = {
        apiUrls.anthropic-messages = "https://direct.example.com";
        apiKeyFile = "/run/secrets/direct-key";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Profile fixtures
  # ------------------------------------------------------------------------------------------------
  directProfile = {
    provider = "direct";
    channel = null;
    family = "claude";
    defaultsKey = null;
    proseModel = null;
  };

  gatewayProfile = {
    provider = "gateway";
    channel = "anthropic";
    family = "claude";
  };

  testProfiles = {
    direct-claude = directProfile // {
      nativeWebSearch = false;
      clients = [ "claude-code" ];
    };

    direct-prose = directProfile // {
      proseModel = "writer";
      nativeWebSearch = null;
      clients = null;
    };

    gateway-anthropic = gatewayProfile // {
      defaultsKey = null;
      proseModel = null;
      nativeWebSearch = null;
    };

    gateway-custom-prose = gatewayProfile // {
      proseModel = "alternate-writer";
    };

    gateway-unknown-prose = gatewayProfile // {
      proseModel = "nonexistent-model";
    };

    gateway-bare-prose = gatewayProfile // {
      proseModel = "bare-writer";
    };

    gateway-hybrid = {
      provider = "gateway";
      defaultsKey = "hybrid";
    };

    gateway-bare-hybrid = {
      provider = "gateway";
      defaultsKey = "bare-hybrid";
    };

    gateway-untyped = {
      provider = "gateway";
      defaultsKey = "bare-untyped";
    };
  };

  resolvedClaude = resolver.resolveProfiles {
    profiles = testProfiles;
    nativeFamily = "claude";
    allowedChannels = [
      "anthropic"
      "google"
      "local"
    ];
    client = "claude-code";
  };

  resolvedAnthropicOnly = resolver.resolveProfiles {
    profiles = testProfiles;
    nativeFamily = "claude";
    allowedChannels = [ "anthropic" ];
    client = "codex";
  };

  resolvedDirectOnly = resolver.resolveProfiles {
    profiles = testProfiles;
    nativeFamily = "claude";
    allowedProviders = [ "direct" ];
    client = "claude-code";
  };

  resolvedNativeProfiles = resolver.resolveProfiles {
    profiles = {
      inherit (testProfiles) direct-claude;
      anthropic = {
        provider = "direct";
        family = "claude";
        nativeWebSearch = false;
      };
    };
    nativeProfiles = {
      anthropic = "claude";
      google = "gemini";
    };
    client = "claude-code";
  };

  resolvedNativeSubset = resolver.resolveProfiles {
    nativeProfiles = {
      anthropic = "claude";
      google = "gemini";
    };
    enabledProfiles = [ "google" ];
  };
in
check "lib-profiles" [
  {
    name = "apiKeyFileFor prefers client override";
    ok =
      agentsLib.profiles.apiKeyFileFor gatewayProvider "claude-code" == "/run/secrets/claude-key"
      && agentsLib.profiles.apiKeyFileFor gatewayProvider "codex" == "/run/secrets/default-key"
      && agentsLib.profiles.apiKeyFileFor null "claude-code" == null;
  }
  {
    name = "injects official profile for nativeFamily";
    ok =
      resolvedClaude.official.provider == null
      && resolvedClaude.official.nativeWebSearch
      && resolvedClaude.official.roles.default.modelId == "primary"
      && resolvedClaude.official.roles.plan.effort == "high"
      && resolvedClaude.official.roles.small.modelId == "small"
      && resolvedClaude.official.workloads.prose.modelId == "primary";
  }
  {
    name = "synthesizes nativeProfiles without official and respects overrides and enabledProfiles";
    ok =
      !(resolvedNativeProfiles ? official)
      && resolvedNativeProfiles.google.provider == null
      && resolvedNativeProfiles.google.nativeWebSearch
      && resolvedNativeProfiles.google.roles.default.modelId == "writer"
      && resolvedNativeProfiles.anthropic.provider == "direct"
      && !resolvedNativeProfiles.anthropic.nativeWebSearch
      && resolvedNativeProfiles ? direct-claude
      && !(resolvedNativeSubset ? official)
      && resolvedNativeSubset ? google
      && !(resolvedNativeSubset ? anthropic);
  }
  {
    name = "resolves direct provider without channel rewriting";
    ok =
      resolvedClaude.direct-claude.roles.default.modelId == "primary"
      && resolvedClaude.direct-claude.roles.default.source == "direct-claude"
      && !resolvedClaude.direct-claude.nativeWebSearch;
  }
  {
    name = "handles null-valued optional fields and explicit direct proseModel api";
    ok =
      !resolvedClaude.direct-prose.nativeWebSearch
      && resolvedClaude.direct-prose.roles.default.modelId == "primary"
      && resolvedClaude.direct-prose.workloads.prose.modelId == "writer"
      && resolvedClaude.direct-prose.workloads.prose.api == "openai-chat-completions";
  }
  {
    name = "resolves gateway channel IDs and prose workload with null optional fields";
    ok =
      resolvedClaude.gateway-anthropic.roles.default.modelId == "route/primary"
      && resolvedClaude.gateway-anthropic.roles.default.source == "gateway-anthropic"
      && resolvedClaude.gateway-anthropic.roles.task.modelId == "standard"
      && !resolvedClaude.gateway-anthropic.nativeWebSearch
      && resolvedClaude.gateway-anthropic.workloads.prose.modelId == "google/writer";
  }
  {
    name = "resolves explicit gateway proseModel and falls back when disallowed or unknown";
    ok =
      resolvedClaude.gateway-custom-prose.workloads.prose.modelId == "google/alternate-writer"
      && resolvedClaude.gateway-custom-prose.workloads.prose.api == "openai-responses"
      && resolvedAnthropicOnly.gateway-custom-prose.workloads.prose.modelId == "route/primary"
      && resolvedClaude.gateway-unknown-prose.workloads.prose.modelId == "route/primary";
  }
  {
    name = "resolves bare-alias cross-channel prose via family match with fallback";
    ok =
      resolvedClaude.gateway-bare-prose.workloads.prose.channel == "google"
      && resolvedClaude.gateway-bare-prose.workloads.prose.family == "gemini"
      && resolvedClaude.gateway-bare-prose.workloads.prose.modelId == "bare-writer"
      && resolvedClaude.gateway-bare-prose.workloads.prose.source == "gateway-google"
      && resolvedClaude.gateway-bare-prose.workloads.prose.api == "openai-responses"
      && resolvedAnthropicOnly.gateway-bare-prose.workloads.prose.channel == "anthropic"
      && resolvedAnthropicOnly.gateway-bare-prose.workloads.prose.modelId == "route/primary";
  }
  {
    name = "resolves hybrid profile across multi-channel models";
    ok =
      resolvedClaude.gateway-hybrid.roles.default.modelId == "google/writer"
      && resolvedClaude.gateway-hybrid.roles.default.channel == "google"
      && resolvedClaude.gateway-hybrid.roles.default.family == "gemini"
      && resolvedClaude.gateway-hybrid.roles.small.modelId == "route/small"
      && resolvedClaude.gateway-hybrid.roles.small.family == "claude"
      && resolvedClaude.gateway-hybrid.nativeWebSearch;
  }
  {
    name = "resolves bare-alias family fallbacks, explicit channelId precedence, and channel filtering";
    ok =
      resolvedClaude.gateway-bare-hybrid.roles.default.channel == "google"
      && resolvedClaude.gateway-bare-hybrid.roles.default.modelId == "bare-writer"
      && resolvedClaude.gateway-bare-hybrid.roles.task.channel == "anthropic"
      && resolvedClaude.gateway-bare-hybrid.roles.task.modelId == "standard"
      && resolvedClaude.gateway-bare-hybrid.roles.small.channel == "local"
      && resolvedClaude.gateway-bare-hybrid.roles.small.modelId == "local/small"
      && !(resolvedAnthropicOnly ? gateway-bare-hybrid)
      && !(resolvedClaude ? gateway-untyped);
  }
  {
    name = "filters by client, allowedProviders, and allowedChannels";
    ok =
      !(resolvedAnthropicOnly ? direct-claude)
      && !(resolvedAnthropicOnly ? gateway-hybrid)
      && resolvedAnthropicOnly.gateway-anthropic.workloads.prose.modelId == "route/primary"
      && resolvedDirectOnly ? official
      && resolvedDirectOnly ? direct-claude
      && !(resolvedDirectOnly ? gateway-anthropic);
  }
  {
    name = "rejects undeclared provider in resolveProfile and resolveProfiles";
    ok =
      let
        profile = {
          provider = "undeclared";
          family = "claude";
        };
      in
      throws (
        resolver.resolveProfile {
          name = "missing-provider";
          inherit profile;
        }
      )
      && throws (resolver.resolveProfiles { profiles.missing-provider = profile; });
  }
]
