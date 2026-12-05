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
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.computerUse = {
    enable = lib.mkEnableOption "macOS computer-use tools (CuaDriver)";

    cuaDriver.enable = lib.mkOption {
      type = lib.types.bool;
      default = cfg.enable;
      defaultText = lib.literalExpression "config.agents.computerUse.enable";
      description = "Install CuaDriver desktop automation app via Homebrew cask";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.cuaDriver.enable {
    assertions = [
      {
        assertion = config.homebrew.enable or false;
        message = "agents.computerUse requires homebrew.enable = true";
      }
    ];

    homebrew.casks = [ "cuadriver" ];
  };
}
