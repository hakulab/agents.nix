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
    dock-icon-preference = "app-default";
    selected-avatar-id = "codex";
    avatar-overlay-pet-visible = false;
    usePointerCursors = true;
    pagesFullWidth = false;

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
    show-educational-tips = false;
    agent-usage-reset-enabled = true;
    notifications-sound = "default";
    notifications-turn-mode = "unfocused";

    projectlessWorkspaceRoot = "${homeDir}/Codex";
    open-link-in-target-preference = "in-app-browser";
    open-local-url-in-target-preference = "in-app-browser";
    browser-show-full-url = true;
    git-pull-request-merge-method = "squash";
    git-create-pull-request-as-draft = false;
    git-show-sidebar-pr-icons = true;
    worktree-upstream-refresh-mode = "best-effort";
    worktree-auto-cleanup-enabled = true;
    worktree-keep-count = 15;

    preventSleepWhileRunning = true;
    keepRemoteControlAwakeWhilePluggedIn = true;
    autoInstallUpdatesWhenIdle = false;

    external-agent-import-sync-enabled = false;
    external-agent-import-sync-item-types = {
      AGENTS_MD = "original";
      COMMANDS = "original";
      CONFIG = "original";
      HOOKS = "original";
      MCP_SERVER_CONFIG = "original";
      MEMORY = "original";
      PLUGINS = "original";
      SESSIONS = "original";
      SKILLS = "original";
      SUBAGENTS = "original";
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
      default = pkgs.stdenv.hostPlatform.isDarwin;
      description = "Manage Codex desktop preferences and Chronicle feature flag";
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
    desktop = defaults;
    features.chronicle = true;
  };
}
