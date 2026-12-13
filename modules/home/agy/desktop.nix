# ==================================================================================================
# Antigravity Desktop Configuration (agents.agy.desktop)
# ==================================================================================================

{
  devkit,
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
  dk = devkit.lib.mkLib pkgs;
  json = pkgs.formats.json { };

  configDir = config.agents.resolved.configDirs.agy;
  appStorageDir =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/Antigravity"
    else
      "${config.xdg.configHome}/Antigravity";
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
          fontSize = 16;
          conversationWidth = "CONVERSATION_WIDTH_DEFAULT";
          artifactWidth = "ARTIFACT_WIDTH_DEFAULT";
          contextUsageIndicatorEnabled = true;
          enableNotificationsForSpecialEvents = true;
          enableSoundsForSpecialEvents = true;
          nativeMemoryEnabled = false;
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
        sidebar_auto_pin = "false";

        sendMessageShortcut = "modEnter";
        revertModalConversationOnly = "true";
        keepComputerAwake = "false";
        fileViewerWordWrap = "false";
        reviewChangesIgnoreWhitespace = "false";
        "jetski.fontSize" = "16";
      };

      activateConfig = dk.writeNuApplication {
        name = "activate-agy-config";
        text = builtins.readFile (scriptsDir + "/agy/activate-config.nu");
        runtimeInputs = [ pkgs.coreutils ];
        libDirs = [ dk.nuLib ];
        flags.config = json.generate "activate-agy-config.json" {
          inherit configDir;
          config = desktopConfig;
          inherit appStorageDir appStorage;
        };
      };
    in
    lib.mkIf (agyCfg.enable && cfg.enable) {
      home.activation.agyMutableConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${lib.getExe activateConfig}
      '';
    };
}
