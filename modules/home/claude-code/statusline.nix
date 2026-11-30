# ==================================================================================================
# Claude Code Statusline
# ==================================================================================================

{
  lib,
  agentsLib,
  resolved,
  statuslineCfg,
}:

let
  defaultModels = agentsLib.models.statuslineModels resolved.modelCatalog;

  models = defaultModels // statuslineCfg.models;

  baseSettings = {
    inherit models;
  }
  // lib.optionalAttrs (statuslineCfg.costSources != [ ]) {
    cost_sources = statuslineCfg.costSources;
  };

  settings = lib.recursiveUpdate baseSettings statuslineCfg.extraSettings;
in
{
  enable = true;
  inherit (statuslineCfg) package;
  inherit settings;
}
