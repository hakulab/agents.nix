# ==================================================================================================
# Antigravity Desktop Configuration (agents.agy.desktop)
# ==================================================================================================

{
  devkit,
  nuModules,
  scriptsDir,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  agyCfg = config.agents.agy;
  cfg = agyCfg.desktop;
  configDir = config.agents.resolved.configDirs.agy;
  dk = devkit.lib.mkLib pkgs;
  json = pkgs.formats.json { };
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agy.desktop = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = pkgs.stdenv.isDarwin;
      description = "Provision Antigravity Desktop configuration in ~/.gemini/config/config.json";
    };

    userSettings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Overrides recursively merged onto the default Antigravity Desktop userSettings";
    };

    plugins = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options.enabled = lib.mkOption {
            type = lib.types.bool;
            description = "Whether this Antigravity Desktop plugin is enabled";
          };
        }
      );
      default = {
        swarm.enabled = true;
      };
      description = "Antigravity Desktop plugin enablement table merged into config.json";
    };

    extraConfig = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Additional top-level fields recursively merged into config.json";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config =
    let
      inherit (agyCfg) permissionSettings;

      desktopDefaults = {
        autoExecutionPolicy = "CASCADE_COMMANDS_AUTO_EXECUTION_EAGER";
        artifactReviewMode = "ARTIFACT_REVIEW_MODE_TURBO";
        permissionPreset = "AGENT_PERMISSION_PRESET_TURBO";

        inherit (permissionSettings) enableTerminalSandbox;
        allowAgentAccessNonWorkspaceFiles = permissionSettings.allowNonWorkspaceAccess;
        nonWorkspaceFileAccessPolicy = "AGENT_SETTING_POLICY_ALLOW";
        globalPermissionGrants = permissionSettings.permissions;

        themeMode = "THEME_MODE_INHERIT";
        contextUsageIndicatorEnabled = true;
        enableNotificationsForSpecialEvents = true;
        enableSoundsForSpecialEvents = true;
        queuedMessageDeliveryStrategy = "MESSAGE_DELIVERY_STRATEGY_NEXT_INVOCATION";
        remoteControlEnabled = true;
        useAiCredits = false;
      };

      desktopUserSettings = lib.recursiveUpdate desktopDefaults cfg.userSettings;

      desktopConfig = lib.recursiveUpdate (
        {
          userSettings = desktopUserSettings;
        }
        // lib.optionalAttrs (cfg.plugins != { }) {
          inherit (cfg) plugins;
        }
      ) cfg.extraConfig;

      activateConfig = dk.writeNuApplication {
        name = "activate-agy-config";
        text = builtins.readFile (scriptsDir + "/agy/activate-config.nu");
        runtimeInputs = [ pkgs.coreutils ];
        libDirs = [ nuModules ];
        flags.config = json.generate "activate-agy-config.json" {
          inherit configDir;
          config = desktopConfig;
        };
      };
    in
    lib.mkIf (agyCfg.enable && cfg.enable) {
      home.activation.agyMutableConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${lib.getExe activateConfig}
      '';
    };
}
