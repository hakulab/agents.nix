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
  mkModelPreset =
    workload:
    {
      provider = workload.source;
      model = workload.modelId;
      max_output_tokens = workload.model.maxTokens;
    }
    // lib.optionalAttrs (workload.effort != null) {
      reasoning_effort = workload.effort;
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
      cost =
        if entry.channel != null && (model.channelBilledCost or { }) ? ${entry.channel} then
          model.channelBilledCost.${entry.channel}
        else if entry.channel != null && (model.channelCost or { }) ? ${entry.channel} then
          model.channelCost.${entry.channel}
        else if entry.channel == null && (model.cost or null) != null then
          model.cost
        else
          null;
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
    // lib.optionalAttrs (cost != null) {
      pricing = {
        inherit (cost) input output;
      }
      // lib.optionalAttrs ((cost.cacheRead or null) != null) {
        cache_read = cost.cacheRead;
      }
      // lib.optionalAttrs ((cost.cacheWrite or null) != null) {
        cache_write = cost.cacheWrite;
      };
    };

  entriesByKey = lib.groupBy (entry: "${wireForApi entry.api}:${entry.modelId}") workloadEntries;
  modelEntries = lib.mapAttrsToList (_: entries: mkModelEntry (lib.head entries)) entriesByKey;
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
