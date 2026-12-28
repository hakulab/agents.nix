# ==================================================================================================
# Shared Agent Roles Module (agents.roles)
# ==================================================================================================

{
  assetsDir,
  promptFragments,
}:

{
  config,
  lib,
  ...
}:

let
  cfg = config.agents;

  # ------------------------------------------------------------------------------------------------
  # Submodule types
  # ------------------------------------------------------------------------------------------------
  roleSubmodule = lib.types.submodule {
    options = {
      description = lib.mkOption {
        type = lib.types.str;
        description = "Short description of when to delegate to this role";
      };

      prompt = lib.mkOption {
        type = lib.types.lines;
        description = "System prompt text for this agent role";
      };

      workload = lib.mkOption {
        type = lib.types.enum [
          "default"
          "flagship"
          "standard"
          "mini"
          "prose"
        ];
        default = "standard";
        description = "Workload tier selected for this role";
      };

      skills = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Skills preloaded for this role by harnesses that support role skill lists";
      };

      claude = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Claude Code-specific role fields";
      };

      codex = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Codex-specific role fields";
      };

      omp = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Oh My Pi-specific role fields";
      };

      agy = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Antigravity CLI-specific role fields";
      };

      oxide-code = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Oxide Code-specific role fields";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Role normalization
  # ------------------------------------------------------------------------------------------------
  defaultDefinitions = import ./definitions.nix {
    inherit lib assetsDir promptFragments;
  };

  toLine = text: lib.replaceStrings [ "\n" ] [ " " ] (lib.trim text);

  normalizeRoles = lib.mapAttrs (
    _: role:
    role
    // {
      description = toLine role.description;
      prompt = lib.trim role.prompt;
    }
  );

  agentRoles = normalizeRoles cfg.roles.definitions;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents = {
    roles = {
      definitions = lib.mkOption {
        type = lib.types.attrsOf roleSubmodule;
        default = { };
        description = "Shared agent role definitions available to assistant adapters";
      };
    };

    resolved = {
      agentRoles = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        readOnly = true;
        description = "Resolved normalized shared agent role definitions";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents = {
    roles.definitions = lib.mapAttrs (
      _: role:
      lib.mapAttrs (
        _: value:
        if builtins.isAttrs value then lib.mapAttrs (_: lib.mkDefault) value else lib.mkDefault value
      ) role
    ) defaultDefinitions;

    resolved = {
      inherit agentRoles;
    };
  };
}
