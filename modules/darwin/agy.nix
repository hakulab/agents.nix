# ==================================================================================================
# Antigravity Desktop Darwin Module
# ==================================================================================================

{
  config,
  lib,
  ...
}:

let
  cfg = config.agents.agy.desktop;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agy.desktop = {
    enable = lib.mkEnableOption "Antigravity Desktop app (Homebrew cask)";
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.homebrew.enable or false;
        message = "agents.agy.desktop requires homebrew.enable = true";
      }
    ];

    homebrew.casks = [ "antigravity" ];
  };
}
