# ==================================================================================================
# Claude Code Statusline
# ==================================================================================================

{
  lib,
  agentsLib,
  resolved,
  statuslinePackage,
  statuslineCfg,
}:

let
  models = agentsLib.models.statuslineModels resolved.modelCatalog;

  settings = {
    inherit models;
  }
  // lib.optionalAttrs (statuslineCfg.costSources != [ ]) {
    cost_sources = statuslineCfg.costSources;
  };
in
{
  enable = true;
  package = statuslinePackage;
  inherit settings;
}
