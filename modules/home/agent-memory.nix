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

  anyHarnessEnabled =
    (config.agents.claude-code.enable or false)
    || (config.agents.codex.enable or false)
    || (config.agents.omp.enable or false)
    || (config.agents.agy.enable or false)
    || (config.agents.oxide-code.enable or false);
in
{
  imports = [ sharedModule ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agent-memory = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = anyHarnessEnabled;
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
