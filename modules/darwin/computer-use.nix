# ==================================================================================================
# Computer-Use Tools Darwin Module
# ==================================================================================================

{
  config,
  lib,
  ...
}:

let
  cfg = config.agents.computerUse;
  anyEnabled = cfg.cuaDriver.enable || cfg.peekaboo.enable;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.computerUse = {
    enable = lib.mkEnableOption "macOS computer-use tools (CuaDriver and Peekaboo)";

    cuaDriver.enable = lib.mkOption {
      type = lib.types.bool;
      default = cfg.enable;
      defaultText = lib.literalExpression "config.agents.computerUse.enable";
      description = "Install CuaDriver desktop automation app via Homebrew cask";
    };

    peekaboo.enable = lib.mkOption {
      type = lib.types.bool;
      default = cfg.enable;
      defaultText = lib.literalExpression "config.agents.computerUse.enable";
      description = "Install Peekaboo macOS UI automation CLI via Homebrew formula";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf anyEnabled {
    assertions = [
      {
        assertion = config.homebrew.enable or false;
        message = "agents.computerUse requires homebrew.enable = true";
      }
    ];

    homebrew = {
      casks = lib.mkIf cfg.cuaDriver.enable [ "cuadriver" ];
      brews = lib.mkIf cfg.peekaboo.enable [ "peekaboo" ];
    };
  };
}
