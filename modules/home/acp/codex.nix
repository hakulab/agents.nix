# ==================================================================================================
# Codex ACP Adapter (agents.acp.codexAdapter)
# ==================================================================================================

{
  config,
  lib,
  llmAgentsPackages,
  profileBin,
  programExecutable,
  mkAdapter,
}:

let
  adapterCfg = config.agents.acp.codexAdapter;
  defaultExecutable = programExecutable "codex" (config.programs.codex or { });

  package = mkAdapter {
    pkg = adapterCfg.package;
    bin = "codex-acp";
    executableVar = "CODEX_PATH";
    inherit (adapterCfg) executable;
  };
in
{
  options = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install and register the codex-acp adapter";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = llmAgentsPackages.codex-acp;
      description = "Package providing the codex-acp binary";
    };

    executable = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = defaultExecutable;
      description = "Path exported as CODEX_PATH for codex-acp";
    };
  };

  packages = lib.optional adapterCfg.enable package;

  agents = lib.optionalAttrs adapterCfg.enable {
    codex.argv = [ (profileBin "codex-acp") ];
  };
}
