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
  anyEnabled = cfg.chatgpt.enable || cfg.grokBuild.enable;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.desktopApps = {
    chatgpt.enable = lib.mkEnableOption "ChatGPT desktop app (Homebrew cask)";
    grokBuild.enable = lib.mkEnableOption "Grok Build (formerly Cursor) desktop editor (Homebrew cask)";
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
      lib.optional cfg.chatgpt.enable "chatgpt" ++ lib.optional cfg.grokBuild.enable "grok-build-app";
  };
}
