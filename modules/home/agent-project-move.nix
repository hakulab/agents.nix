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
  package = flake-catalog.packages.${pkgs.stdenv.hostPlatform.system}.agent-project-move;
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
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    programs.agent-project-move = {
      enable = true;
      inherit package;
      # Managed by agents.skills.
      skillDirectories = [ ];
    };

    agents.skills.sources = {
      agent-project-move = lib.mkDefault "${package}/share/skills/agent-project-move";
    };
  };
}
