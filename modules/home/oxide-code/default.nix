# ==================================================================================================
# Oxide Code Home Manager Module (agents.oxide-code)
# ==================================================================================================

{
  flake-catalog,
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
    enabledServers = resolved.mcp.enabledServerNames;
  };

  oxConfig = {
    statusline.enabled = true;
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
      default = flake-catalog.packages.${pkgs.stdenv.hostPlatform.system}.oxide-code;
      defaultText = lib.literalExpression "flake-catalog.packages.\${system}.oxide-code";
      description = "Oxide Code package to install (defaults to ox with bundled official plugins)";
    };

    auth = {
      defaultProfile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Profile name from agents.profiles used to set default_model in config.toml";
      };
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
      "ox/config.toml".source = toml.generate "ox-config.toml" oxConfig;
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
