# ==================================================================================================
# Oxide Code Home Manager Module (agents.oxide-code)
# ==================================================================================================

{
  oxide-code,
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
  cfg = config.agents.oxide-code;
  resolved = config.agents.resolved;
  toml = pkgs.formats.toml { };
  enabledProfiles = resolved.clientProfiles.oxide-code;

  profiles = import ./profiles.nix {
    inherit lib agentsLib;
    inherit (config.agents) providers;
    profiles = enabledProfiles;
  };

  mcp = import ./mcp.nix {
    inherit lib resolved;
    inherit (cfg.mcp) deferTools disabledServers;
  };

  generatedConfig = {
    statusline = lib.recursiveUpdate { enabled = cfg.statusline.enable; } cfg.statusline.settings;
  }
  // lib.optionalAttrs (cfg.auth.defaultProfile != null) {
    default_model = cfg.auth.defaultProfile;
  }
  // lib.optionalAttrs (profiles.providersConfig != { }) {
    providers = profiles.providersConfig;
  }
  // lib.optionalAttrs (profiles.modelsConfig != { }) {
    models = profiles.modelsConfig;
  }
  // lib.optionalAttrs (profiles.profilesConfig != { }) {
    profiles = profiles.profilesConfig;
  };

  finalConfig = lib.recursiveUpdate generatedConfig cfg.settings;
in
{
  imports = [ sharedModule ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.oxide-code = {
    enable = lib.mkEnableOption "Oxide Code (ox) coding agent";

    package = lib.mkOption {
      type = lib.types.package;
      default = oxide-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "oxide-code.packages.\${system}.default";
      description = "Oxide Code package to install (defaults to ox with bundled official plugins)";
    };

    auth = {
      defaultProfile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Profile name from agents.profiles used to set default_model in config.toml";
      };
    };

    mcp = {
      deferTools = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Defer loading MCP tool schemas until requested by the model";
      };

      disabledServers = agentsLib.mcp.mkDisabledServersOption {
        description = "MCP servers to exclude from Oxide Code";
      };
    };

    statusline = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable the built-in Oxide Code statusline plugin";
      };

      settings = lib.mkOption {
        inherit (toml) type;
        default = { };
        description = "Additional settings recursively merged into [statusline] in config.toml";
      };
    };

    settings = lib.mkOption {
      inherit (toml) type;
      default = { };
      description = "Additional settings recursively merged into config.toml";
    };
  };

  options.agents.resolved.clientProfiles.oxide-code = agentsLib.profiles.mkClientProfilesOption (
    resolved.resolveProfiles {
      client = "oxide-code";
      predicate = _: profile: (profile.provider or null) != null;
    }
  );

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.auth.defaultProfile == null || enabledProfiles ? ${cfg.auth.defaultProfile};
        message = "agents.oxide-code.auth.defaultProfile '${toString cfg.auth.defaultProfile}' is not an enabled oxide-code profile";
      }
    ];

    home.packages = [ cfg.package ];

    xdg.configFile = {
      "ox/config.toml".source = toml.generate "ox-config.toml" finalConfig;
    }
    // lib.optionalAttrs (mcp.serversConfig != { }) {
      "ox/mcp.toml".source = toml.generate "ox-mcp.toml" mcp.mcpConfig;
    }
    // lib.optionalAttrs (profiles.modelEntries != [ ]) {
      "ox/models.toml".source = toml.generate "ox-models.toml" {
        models = profiles.modelEntries;
      };
    };
  };
}
