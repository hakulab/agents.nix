# ==================================================================================================
# Oxide Code Home Manager Module (agents.oxide-code)
# ==================================================================================================

{
  flake-catalog,
  agentsLib,
  repoRoot,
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
  scriptsDir = lib.path.append repoRoot "scripts";
in
{
  imports = [
    sharedModule
    flake-catalog.homeManagerModules.oxide-code
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.oxide-code = {
    enable = lib.mkEnableOption "Oxide Code (ox) coding agent";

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
  config = lib.mkIf cfg.enable (
    let
      toml = pkgs.formats.toml { };

      # --------------------------------------------------------------------------------------------
      # Subsystem assembly
      # --------------------------------------------------------------------------------------------
      # oxide-code uses ox-plugin-memory natively when defaultPlugins.memory is enabled, so skip
      # the duplicate agentMemory MCP server.
      enabledMcpServers =
        if config.programs.oxide-code.defaultPlugins.memory then
          lib.remove "agentMemory" resolved.mcp.enabledServerNames
        else
          resolved.mcp.enabledServerNames;

      mcp = import ./mcp.nix {
        inherit lib resolved;
        enabledServers = enabledMcpServers;
      };

      enabledProfiles = resolved.clientProfiles.oxide-code;
      defaultProfile =
        if cfg.auth.defaultProfile != null then
          enabledProfiles.${cfg.auth.defaultProfile} or null
        else
          null;

      profiles = import ./profiles.nix {
        inherit lib agentsLib;
        inherit (config.agents) providers;
        profiles = enabledProfiles;
      };

      agents = import ./agents.nix {
        inherit lib resolved;
        defaultProfileName = cfg.auth.defaultProfile;
        inherit defaultProfile;
        inherit (profiles) validEfforts;
      };

      hooks = import ./hooks.nix {
        inherit
          lib
          config
          resolved
          scriptsDir
          ;
      };

      # --------------------------------------------------------------------------------------------
      # Configuration
      # --------------------------------------------------------------------------------------------
      autoClassifierModel =
        if defaultProfile == null then
          null
        else if defaultProfile.workloads ? mini then
          "${cfg.auth.defaultProfile}/mini"
        else
          cfg.auth.defaultProfile;

      guardConfig = {
        auto_classifier = {
          enabled = true;
        }
        // lib.optionalAttrs (autoClassifierModel != null) {
          model = autoClassifierModel;
        };
      };

      oxConfig = {
        tui.preset = "nerd";

        statusline = {
          enabled = true;
          style = "pill";
          left = [
            "model"
            "context"
          ];
          right = [
            "status"
            "expanded"
          ];
          context_thresholds = {
            warn_pct = 50;
            error_pct = 80;
          };
        };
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
      }
      // lib.optionalAttrs (hooks.entries != [ ]) {
        hooks = hooks.entries;
      };
    in
    {
      # --------------------------------------------------------------------------------------------
      # Assertions
      # --------------------------------------------------------------------------------------------
      assertions = [
        {
          assertion = cfg.auth.defaultProfile == null || enabledProfiles ? ${cfg.auth.defaultProfile};
          message = "agents.oxide-code.auth.defaultProfile '${toString cfg.auth.defaultProfile}' is not an enabled oxide-code profile";
        }
      ];

      # --------------------------------------------------------------------------------------------
      # Program configuration
      # --------------------------------------------------------------------------------------------
      programs.oxide-code = {
        enable = true;
        package = flake-catalog.packages.${pkgs.stdenv.hostPlatform.system}.oxide-code;
        defaultPlugins.memory = lib.mkDefault true;
        defaultSkills.enable = lib.mkDefault true;
        settings = oxConfig;
      };

      # --------------------------------------------------------------------------------------------
      # Configuration files
      # --------------------------------------------------------------------------------------------
      xdg = {
        configFile = {
          "ox/guard.toml".source = toml.generate "ox-guard.toml" guardConfig;
        }
        // lib.optionalAttrs (resolved.instructions != "") {
          "ox/AGENTS.md".text = resolved.instructions;
        }
        // lib.optionalAttrs (mcp.serversConfig != { }) {
          "ox/mcp.toml".source = toml.generate "ox-mcp.toml" mcp.mcpConfig;
        }
        // lib.optionalAttrs (profiles.modelEntries != [ ]) {
          "ox/models.toml".source = toml.generate "ox-models.toml" {
            models = profiles.modelEntries;
          };
        }
        // agents.profileFiles;

        dataFile = hooks.dataFiles;
      };
    }
  );
}
