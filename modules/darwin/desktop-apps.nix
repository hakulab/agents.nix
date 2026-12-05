# ==================================================================================================
# Desktop Apps Darwin Module
# ==================================================================================================

{
  config,
  lib,
  ...
}:

let
  cfg = config.agents.desktopApps;
  anyEnabled = cfg.chatgpt.enable || cfg.cursor.enable || cfg.grok.enable;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.desktopApps = {
    chatgpt.enable = lib.mkEnableOption "ChatGPT desktop app (Homebrew cask)";
    cursor.enable = lib.mkEnableOption "Cursor desktop editor (Homebrew cask)";
    grok.enable = lib.mkEnableOption "Grok Build desktop app (Homebrew cask)";
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf anyEnabled {
    assertions = [
      {
        assertion = config.homebrew.enable or false;
        message = "agents.desktopApps requires homebrew.enable = true";
      }
    ];

    homebrew.casks =
      lib.optional cfg.chatgpt.enable "chatgpt"
      ++ lib.optional cfg.cursor.enable "cursor"
      ++ lib.optional cfg.grok.enable "grok-build-app";
  };
}
