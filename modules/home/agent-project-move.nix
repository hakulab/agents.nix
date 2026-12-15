# ==================================================================================================
# Agent Project Move Module (agents.agent-project-move)
# ==================================================================================================

{
  flake-catalog,
  sharedModule,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.agent-project-move;
  flakeCatalogPackages = flake-catalog.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    sharedModule
    flake-catalog.homeManagerModules.agent-project-move
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agent-project-move = {
    enable = lib.mkEnableOption "agent-project-move session migration CLI";

    package = lib.mkOption {
      type = lib.types.package;
      default = flakeCatalogPackages.agent-project-move;
      description = "Package providing the agent-project-move CLI and skill";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    programs.agent-project-move = {
      enable = true;
      inherit (cfg) package;
      # Managed by agents.skills.
      skillDirectories = [ ];
    };

    agents.skills.sources = {
      agent-project-move = lib.mkDefault "${cfg.package}/share/skills/agent-project-move";
    };
  };
}
