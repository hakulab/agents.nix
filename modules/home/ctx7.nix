# ==================================================================================================
# Context7 CLI Module (agents.ctx7)
# ==================================================================================================

{
  nixpkgs-unstable,
  agentsLib,
  sharedModule,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.ctx7;
  package = nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.ctx7;

  ctx7Pkg =
    if cfg.apiKeyFile != null then
      agentsLib.wrapPackage {
        inherit pkgs;
        pkg = package;
        envFiles.CONTEXT7_API_KEY = cfg.apiKeyFile;
      }
    else
      package;
in
{
  imports = [ sharedModule ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.ctx7 = {
    enable = lib.mkEnableOption "Context7 CLI (ctx7)";

    apiKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Runtime file path containing the Context7 API key";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    home.packages = [ ctx7Pkg ];
  };
}
