# ==================================================================================================
# Default Model Catalog and Workload Policy
# ==================================================================================================

{
  lib,
}:

let
  # ------------------------------------------------------------------------------------------------
  # Family capabilities
  # ------------------------------------------------------------------------------------------------
  claudeCommon = {
    family = "claude";
    vendor = "anthropic";
    apis = [ "anthropic-messages" ];

    contextWindow = 1000000;
    maxTokens = 128000;
    autoCompactTokens = 400000;
    input = [
      "text"
      "image"
    ];

    reasoning = true;
    thinking = {
      mode = "anthropic-adaptive";
      efforts = [
        "low"
        "medium"
        "high"
        "xhigh"
        "max"
      ];
      defaultLevel = "medium";
    };
  };

  gptCommon = {
    family = "gpt";
    vendor = "openai";
    apis = [ "openai-responses" ];

    contextWindow = 1050000;
    maxTokens = 128000;
    autoCompactTokens = 272000;
    input = [
      "text"
      "image"
    ];

    reasoning = true;
    thinking = {
      mode = "effort";
      efforts = [
        "low"
        "medium"
        "high"
        "xhigh"
        "max"
      ];
      defaultLevel = "high";
    };
  };

  geminiCommon = {
    family = "gemini";
    vendor = "google";
    apis = [
      "openai-chat-completions"
      "openai-responses"
    ];

    contextWindow = 1048576;
    maxTokens = 65536;
    autoCompactTokens = 400000;
    input = [
      "text"
      "image"
      "pdf"
    ];

    reasoning = true;
    thinking = {
      mode = "effort";
      efforts = [
        "low"
        "medium"
        "high"
      ];
      defaultLevel = "medium";
    };
  };

  localCommon = {
    family = "local";
    apis = [
      "openai-chat-completions"
      "openai-responses"
    ];

    input = [
      "text"
      "image"
    ];

    reasoning = true;
    thinking = {
      mode = "effort";
      efforts = [
        "low"
        "high"
        "max"
      ];
      defaultLevel = "high";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Default catalog
  # ------------------------------------------------------------------------------------------------
  familyDefaults = {
    claude = {
      default = "claude-opus-5-5";
      flagship = "claude-opus-5-5";
      standard = "claude-sonnet-5-5";
      mini = "claude-haiku-5-5";
    };

    gpt = {
      default = "gpt-6.3-astra";
      flagship = "gpt-6.3-astra";
      standard = "gpt-6.3-astra";
      mini = "gpt-6.1-terra";
    };

    gemini = {
      default = "gemini-4-neon";
      flagship = "gemini-4-neon";
      standard = "gemini-4-neon";
      mini = "gemini-4-hydrogen";
    };
  };

  defaultCatalog = {
    defaults = familyDefaults // {
      prose = "gemini-4-neon";
    };

    models = {
      # --------------------------------------------------------------------------------------------
      # Claude
      # --------------------------------------------------------------------------------------------
      claude-opus-5-5 = claudeCommon // {
        name = "Claude Opus 5.5";
      };

      claude-sonnet-5-5 = claudeCommon // {
        name = "Claude Sonnet 5.5";
      };

      claude-haiku-5-5 = claudeCommon // {
        name = "Claude Haiku 5.5";
      };

      # --------------------------------------------------------------------------------------------
      # GPT
      # --------------------------------------------------------------------------------------------
      "gpt-6.3-astra" = gptCommon // {
        name = "GPT-6.3 Astra";

        channelCost.openai = {
          input = 8.0;
          output = 40.0;
          cacheRead = 0.4;
          cacheWrite = 10.0;
        };
      };

      "gpt-6.2-sol" = gptCommon // {
        name = "GPT-6.2 Sol";

        channelCost.openai = {
          input = 2.0;
          output = 10.0;
          cacheRead = 0.1;
          cacheWrite = 2.5;
        };
      };

      "gpt-6.1-terra" = gptCommon // {
        name = "GPT-6.1 Terra";

        channelCost.openai = {
          input = 1.0;
          output = 5.0;
          cacheRead = 0.05;
          cacheWrite = 1.25;
        };
      };

      "gpt-6-luna" = gptCommon // {
        name = "GPT-6 Luna";

        thinking = gptCommon.thinking // {
          defaultLevel = "low";
        };

        channelCost.openai = {
          input = 0.1;
          output = 0.5;
          cacheRead = 0.01;
          cacheWrite = 0.125;
        };
      };

      # --------------------------------------------------------------------------------------------
      # Gemini
      # --------------------------------------------------------------------------------------------
      gemini-4-carbon = geminiCommon // {
        name = "Gemini 4 Carbon";
      };

      gemini-4-neon = geminiCommon // {
        name = "Gemini 4 Neon";

        thinking = geminiCommon.thinking // {
          efforts = [
            "low"
            "medium"
            "high"
            "xhigh"
          ];
        };

        channelCost.google = {
          input = 3.0;
          output = 15.0;
          cacheRead = 0.15;
          cacheWrite = 0.0833333333333333;
        };
      };

      gemini-4-hydrogen = geminiCommon // {
        name = "Gemini 4 Hydrogen";

        thinking = geminiCommon.thinking // {
          efforts = [
            "low"
            "medium"
            "high"
            "xhigh"
          ];
        };

        channelCost.google = {
          input = 1.5;
          output = 7.5;
          cacheRead = 0.075;
          cacheWrite = 0.0833333333333333;
        };
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Optional local catalog
  # ------------------------------------------------------------------------------------------------
  localCatalog = {
    defaults.local = {
      default = "kimi-k3.1-pro";
      flagship = "kimi-k3.1-pro";
      standard = "kimi-k3.1-pro";
      mini = "deepseek-v4.1-flash";
    };

    models = {
      "kimi-k3.1-pro" = localCommon // {
        name = "Kimi K3.1 Pro";
        vendor = "moonshot";

        contextWindow = 409600;
        maxTokens = 131072;
        autoCompactTokens = 320000;

        channelCost.local = {
          input = 2.0;
          output = 10.0;
          cacheRead = 0.2;
          cacheWrite = 0;
        };
      };

      "deepseek-v4.1-flash" = localCommon // {
        name = "DeepSeek V4.1 Flash 1017";
        vendor = "deepseek";

        contextWindow = 1048576;
        maxTokens = 393216;
        autoCompactTokens = 400000;

        channelCost.local = {
          input = 0.15;
          output = 0.60;
          cacheRead = 0.003;
          cacheWrite = 0.15;
        };
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Workload policy
  # ------------------------------------------------------------------------------------------------
  workloadPolicy = {
    claude = {
      default = "medium";
      flagship = "high";
      standard = "medium";
      mini = "low";
    };

    gpt = {
      default = "medium";
      flagship = "high";
      standard = "medium";
      mini = "low";
    };

    gemini = {
      default = "medium";
      flagship = "high";
      standard = "medium";
      mini = "low";
    };
  };

  roleTiers = {
    default = {
      modelTier = "default";
      effortTier = "default";
    };

    plan = {
      modelTier = "flagship";
      effortTier = "flagship";
    };

    task = {
      modelTier = "standard";
      effortTier = "standard";
    };

    small = {
      modelTier = "mini";
      effortTier = "mini";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Family metadata and helpers
  # ------------------------------------------------------------------------------------------------
  familyApis = {
    claude = "anthropic-messages";
    gpt = "openai-responses";
    gemini = "openai-responses";
  };

  modelAliases = {
    claude = {
      flagship = "opus";
      standard = "sonnet";
      mini = "haiku";
    };
  };

  # Runtime transcripts may record either the `<route>/<id>` channel ID or the route-stripped ID.
  channelIds =
    channelId:
    let
      stripped = builtins.match "[^/]+/(.+)" channelId;
    in
    lib.unique ([ channelId ] ++ lib.optional (stripped != null) (builtins.head stripped));

  modelIdFor =
    channels: modelCatalog: key:
    let
      model = modelCatalog.models.${key} or { };
      modelChannelIds = model.channelId or { };
      selected = lib.filter (ch: modelChannelIds ? ${ch}) channels;
      allChannels = builtins.attrValues modelChannelIds;
    in
    if selected != [ ] then
      modelChannelIds.${lib.head selected}
    else if channels == [ ] && allChannels != [ ] then
      lib.head allChannels
    else
      key;

  geminiSlugFor =
    {
      modelId,
      effort,
      model,
      ...
    }:
    lib.last (lib.splitString "/" modelId)
    + lib.optionalString (effort != null && (model.thinking.mode or null) == "effort") "-${effort}";

  statuslineModels =
    modelCatalog:
    lib.concatMapAttrs (
      id: model:
      let
        ids = [ id ] ++ builtins.attrValues (model.channelId or { });
      in
      lib.genAttrs ids (_: model.name)
    ) modelCatalog.models;

  extendCatalog =
    {
      base ? defaultCatalog,
      models ? { },
      defaults ? { },
    }:
    {
      defaults = lib.recursiveUpdate base.defaults defaults;
      models = lib.recursiveUpdate base.models models;
    };
in
{
  inherit
    defaultCatalog
    localCatalog
    workloadPolicy
    roleTiers
    familyApis
    modelAliases
    channelIds
    modelIdFor
    geminiSlugFor
    statuslineModels
    extendCatalog
    ;
}
