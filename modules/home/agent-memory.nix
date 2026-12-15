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
  skillsDir = "${cfg.package}/share/agent-memory/skills";
in
{
  imports = [ sharedModule ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agent-memory = {
    enable = lib.mkEnableOption "agent-memory cross-harness memory engine";

    package = lib.mkOption {
      type = lib.types.package;
      default = flake-catalog.packages.${system}.agent-memory;
      defaultText = lib.literalExpression "flake-catalog.packages.\${system}.agent-memory";
      description = "Package providing the agent-memory CLI, MCP server, and bundled skills";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    agents = {
      mcp.presets.agentMemory = {
        enable = lib.mkDefault true;
        package = lib.mkDefault cfg.package;
      };

      skills.sources = {
        memory-dream = lib.mkDefault "${skillsDir}/memory-dream";
        memory-migrate = lib.mkDefault "${skillsDir}/memory-migrate";
      };
    };
  };
}
