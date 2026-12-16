# ==================================================================================================
# Agent Memory Module (agents.agent-memory)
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
  cfg = config.agents.agent-memory;
  system = pkgs.stdenv.hostPlatform.system;
  package = flake-catalog.packages.${system}.agent-memory;
  skillsDir = "${package}/share/agent-memory/skills";
in
{
  imports = [ sharedModule ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agent-memory = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = config.agents.resolved.anyHarnessEnabled;
      description = "Whether to enable the agent-memory cross-harness memory engine";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    home.packages = [ package ];

    agents = {
      mcp.presets.agentMemory.enable = lib.mkDefault true;

      skills.sources = {
        memory-dream = lib.mkDefault "${skillsDir}/memory-dream";
        memory-migrate = lib.mkDefault "${skillsDir}/memory-migrate";
      };
    };
  };
}
