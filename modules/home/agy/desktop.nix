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
  appStorageDir =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/Antigravity"
    else
      "${config.xdg.configHome}/Antigravity";
  dk = devkit.lib.mkLib pkgs;
  json = pkgs.formats.json { };
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agy.desktop.enable = lib.mkOption {
    type = lib.types.bool;
    default = pkgs.stdenv.hostPlatform.isDarwin;
    description = "Provision Antigravity Desktop ~/.gemini/config/config.json and app_storage.json";
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config =
    let
      inherit (agyCfg) permissionSettings;

      desktopConfig = {
        userSettings = {
          autoExecutionPolicy = "CASCADE_COMMANDS_AUTO_EXECUTION_EAGER";
          artifactReviewMode = "ARTIFACT_REVIEW_MODE_TURBO";
          permissionPreset = "AGENT_PERMISSION_PRESET_TURBO";

          inherit (permissionSettings) enableTerminalSandbox;
          allowAgentAccessNonWorkspaceFiles = permissionSettings.allowNonWorkspaceAccess;
          nonWorkspaceFileAccessPolicy = "AGENT_SETTING_POLICY_ALLOW";
          globalPermissionGrants = permissionSettings.permissions;

          themeMode = "THEME_MODE_INHERIT";
          conversationWidth = "CONVERSATION_WIDTH_WIDE";
          artifactWidth = "ARTIFACT_WIDTH_WIDE";
          contextUsageIndicatorEnabled = true;
          enableNotificationsForSpecialEvents = true;
          enableSoundsForSpecialEvents = true;
          nativeMemoryEnabled = true;
          queuedMessageDeliveryStrategy = "MESSAGE_DELIVERY_STRATEGY_NEXT_INVOCATION";
          remoteControlEnabled = true;
          useAiCredits = false;
        };

        plugins.swarm.enabled = true;
      };

      appStorage = {
        projectsGroupBy = "project";
        projectsSortBy = "last_updated";
        pinned_conversations_sort = "last_updated";
        projectsFolderSortBy = "custom";
        projectsSubtitleOptionV3 = "on";
        conversationDecorationPullRequests = "on";
        sidebar_auto_pin = "true";
        sendMessageShortcut = "modEnter";
        revertModalConversationOnly = "true";
        keepComputerAwake = "true";
        fileViewerWordWrap = "true";
        reviewChangesIgnoreWhitespace = "true";
      };

      activateConfig = dk.writeNuApplication {
        name = "activate-agy-config";
        text = builtins.readFile (scriptsDir + "/agy/activate-config.nu");
        runtimeInputs = [ pkgs.coreutils ];
        libDirs = [ nuModules ];
        flags.config = json.generate "activate-agy-config.json" {
          inherit
            configDir
            appStorageDir
            appStorage
            ;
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
