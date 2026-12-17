# ==================================================================================================
# Oxide Code Provider, Model, and Profile Configuration
# ==================================================================================================

{
  lib,
  agentsLib,
  providers,
  profiles,
}:

let
  wireForApi =
    api:
    if api == "anthropic-messages" then
      "anthropic"
    else if api == "openai-responses" || api == "openai-chat-completions" then
      "openai"
    else if api == "google" || api == "google-generative-ai" then
      "google"
    else
      throw "oxide-code: unsupported API wire `${api}`";

  workloadEntries = lib.concatMap (
    profile:
    map (workload: workload // { inherit (profile) provider; }) (builtins.attrValues profile.workloads)
  ) (builtins.attrValues profiles);

  # ------------------------------------------------------------------------------------------------
  # Providers
  # ------------------------------------------------------------------------------------------------
  sourceWorkloads = lib.groupBy (entry: entry.source) workloadEntries;

  mkProvider =
    sourceName: entries:
    let
      first = lib.head entries;
      inherit (first) api;
      apis = lib.unique (map (entry: entry.api) entries);
      entryProviders = lib.unique (map (entry: entry.provider) entries);
      provider = providers.${first.provider};
      baseUrl = provider.apiUrls.${api} or provider.baseUrl;
      apiKeyFile = agentsLib.profiles.apiKeyFileFor provider "oxide-code";
      extraHeaders = provider.extraHeaders or { };
      caCertFile = provider.caCertFile or null;
    in
    if builtins.length apis > 1 then
      throw "oxide-code: model source `${sourceName}` mixes APIs: ${lib.concatStringsSep ", " apis}"
    else if builtins.length entryProviders > 1 then
      throw "oxide-code: model source `${sourceName}` mixes providers: ${lib.concatStringsSep ", " entryProviders}"
    else if baseUrl == null then
      throw "oxide-code: model source `${sourceName}` has no baseUrl or apiUrls.${api} on provider `${first.provider}`"
    else
      {
        wire = wireForApi api;
        base_url = baseUrl;
      }
      // lib.optionalAttrs (apiKeyFile != null) {
        api_key_file = apiKeyFile;
      }
      // lib.optionalAttrs (extraHeaders != { }) {
        extra_headers = extraHeaders;
      }
      // lib.optionalAttrs (caCertFile != null) {
        extra_ca_certs = [ caCertFile ];
      };

  providersConfig = lib.mapAttrs mkProvider sourceWorkloads;

  # ------------------------------------------------------------------------------------------------
  # Model presets and profiles
  # ------------------------------------------------------------------------------------------------
  # Matches oxide-code's built-in crates/ox-core/catalog/models.toml.
  builtinCatalogIds = [
    "claude-opus-5-5"
    "claude-sonnet-5-5"
    "claude-haiku-5-5"

    "gemini-4-carbon"
    "gemini-4-neon"
    "gemini-4-hydrogen"

    "gpt-6.3-astra"
    "gpt-6.2-sol"
    "gpt-6.1-terra"
    "gpt-6-luna"
  ];

  mkPricing =
    cost:
    if cost == null then
      null
    else
      {
        inherit (cost) input output;
      }
      // lib.optionalAttrs ((cost.cacheRead or null) != null) {
        cache_read = cost.cacheRead;
      }
      // lib.optionalAttrs ((cost.cacheWrite or null) != null) {
        cache_write = cost.cacheWrite;
      };

  pricingFor =
    {
      billedOnly ? false,
    }:
    entry:
    let
      inherit (entry) channel model;
      hasBilled = channel != null && (model.channelBilledCost or { }) ? ${channel};
      hasChannelCost = channel != null && (model.channelCost or { }) ? ${channel};
      # resolvedModelCatalog defaults channelBilledCost to channelCost, so treat it as an explicit
      # override only when it is set without channelCost or differs from channelCost.
      billedOverride =
        hasBilled
        && (!hasChannelCost || model.channelBilledCost.${channel} != model.channelCost.${channel});
      cost =
        if billedOnly then
          if billedOverride then model.channelBilledCost.${channel} else null
        else if hasBilled then
          model.channelBilledCost.${channel}
        else if hasChannelCost then
          model.channelCost.${channel}
        else if channel == null && (model.cost or null) != null then
          model.cost
        else
          null;
    in
    mkPricing cost;

  mkModelPreset =
    workload:
    let
      isBuiltin = lib.elem workload.modelKey builtinCatalogIds;
      needsExtends =
        isBuiltin
        && workload.modelId != workload.modelKey
        && !(lib.hasSuffix "/${workload.modelKey}" workload.modelId);
      pricing = pricingFor { billedOnly = isBuiltin; } workload;
    in
    {
      provider = workload.source;
      model = workload.modelId;
    }
    // lib.optionalAttrs (!isBuiltin) {
      context_window = workload.model.contextWindow;
      max_output_tokens = workload.model.maxTokens;
    }
    // lib.optionalAttrs needsExtends {
      extends = workload.modelKey;
    }
    // lib.optionalAttrs (workload.effort != null) {
      reasoning_effort = workload.effort;
    }
    // lib.optionalAttrs (pricing != null) {
      inherit pricing;
    };

  modelTiers = [
    "flagship"
    "standard"
    "mini"
    "prose"
  ];

  modelsConfig = lib.concatMapAttrs (
    profileName: profile:
    {
      ${profileName} = mkModelPreset profile.roles.default;
    }
    // builtins.listToAttrs (
      lib.concatMap (
        tier:
        lib.optional (profile.workloads ? ${tier}) (
          lib.nameValuePair "${profileName}/${tier}" (mkModelPreset profile.workloads.${tier})
        )
      ) modelTiers
    )
  ) profiles;

  profilesConfig = lib.mapAttrs (profileName: _: profileName) profiles;

  # ------------------------------------------------------------------------------------------------
  # Model catalog entries
  # ------------------------------------------------------------------------------------------------
  validEfforts = [
    "off"
    "low"
    "medium"
    "high"
    "xhigh"
    "max"
  ];

  # Oxide Code rejects unknown fields in models.toml, so emit only schema fields.
  mkModelEntry =
    entry:
    let
      inherit (entry) model;
      pricing = pricingFor { } entry;
    in
    {
      id = entry.modelId;
      provider_wire = wireForApi entry.api;
      context_window = model.contextWindow;
      max_output_tokens = model.maxTokens;
      supports_reasoning = model.reasoning or false;
      supported_efforts = lib.filter (effort: lib.elem effort validEfforts) (
        model.thinking.efforts or [ ]
      );
      input_modalities = model.input or [ "text" ];
    }
    // lib.optionalAttrs ((model.name or null) != null) {
      inherit (model) name;
    }
    // lib.optionalAttrs ((model.maxAttachmentBytes or null) != null) {
      max_attachment_bytes = model.maxAttachmentBytes;
    }
    // lib.optionalAttrs (pricing != null) {
      inherit pricing;
    };

  customWorkloads = lib.filter (entry: !(lib.elem entry.modelKey builtinCatalogIds)) workloadEntries;
  customById = lib.groupBy (entry: entry.modelId) customWorkloads;
  customModelEntries = lib.mapAttrsToList (_: entries: mkModelEntry (lib.head entries)) customById;

  builtinOverlayWorkloads = lib.filter (
    entry: lib.elem entry.modelKey builtinCatalogIds && (entry.model.maxAttachmentBytes or null) != null
  ) workloadEntries;
  builtinOverlaysById = lib.groupBy (entry: entry.modelKey) builtinOverlayWorkloads;
  builtinOverlayEntries = lib.mapAttrsToList (
    _: entries:
    let
      first = lib.head entries;
    in
    {
      id = first.modelKey;
      max_attachment_bytes = first.model.maxAttachmentBytes;
    }
  ) builtinOverlaysById;

  modelEntries = customModelEntries ++ builtinOverlayEntries;
in
{
  inherit
    providersConfig
    modelsConfig
    profilesConfig
    modelEntries
    validEfforts
    ;
}
