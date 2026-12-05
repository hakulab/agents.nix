# ==================================================================================================
# Codex Desktop Module (agents.codex.desktop)
# ==================================================================================================

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.codex.desktop;
  homeDir = config.home.homeDirectory;

  defaults = {
    appearanceDarkChromeTheme = {
      accent = "#0169cc";
      accentSource = "custom";
      contrast = 50;
      fonts = {
        code = "\"Maple Mono NF CN\"";
      };
      ink = "#fcfcfc";
      opaqueWindows = false;
      semanticColors = {
        diffAdded = "#00a240";
        diffRemoved = "#e02e2a";
        skill = "#b06dff";
      };
      surface = "#111111";
    };

    appearanceDarkCodeThemeId = "codex";
    codeFontSize = 14;
    sansFontSize = 14;
    dock-icon-preference = "codex-system";
    selected-avatar-id = "codex";
    avatar-overlay-pet-visible = false;
    usePointerCursors = true;

    composerEnterBehavior = "cmdAlways";
    followUpQueueMode = "steer";

    enabled-reasoning-efforts = [
      "low"
      "medium"
      "high"
      "xhigh"
      "max"
      "ultra"
      "persistent"
    ];

    show-context-window-usage = true;
    agent-usage-reset-enabled = true;
    notifications-sound = "default";

    projectlessWorkspaceRoot = "${homeDir}/Codex";
    hotkey-window-projectless-default-enabled = true;
    open-link-in-target-preference = "in-app-browser";
    browser-show-full-url = true;
    git-pull-request-merge-method = "squash";
    worktree-upstream-refresh-mode = "best-effort";

    preventSleepWhileRunning = true;
    keepRemoteControlAwakeWhilePluggedIn = true;

    external-agent-import-sync-enabled = false;
    external-agent-import-sync-item-types = {
      CONFIG = "original";
      HOOKS = "original";
      MCP_SERVER_CONFIG = "original";
      PLUGINS = "original";
      SESSIONS = "original";
      SKILLS = "original";
    };
  };
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.codex.desktop = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = pkgs.stdenv.isDarwin;
      description = "Manage Codex desktop preferences and Chronicle feature flag";
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Overrides recursively merged onto the default Codex desktop settings";
    };

    finalSettings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      internal = true;
      readOnly = true;
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.codex.desktop.finalSettings = lib.optionalAttrs cfg.enable {
    desktop = lib.recursiveUpdate defaults cfg.settings;
    features.chronicle = true;
  };
}
