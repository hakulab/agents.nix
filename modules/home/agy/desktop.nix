# ==================================================================================================
# Antigravity Desktop Preferences
# ==================================================================================================

{
  permissionSettings,
}:

{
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
}
