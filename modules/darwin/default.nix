# ==================================================================================================
# Darwin Modules
# ==================================================================================================

{
  self,
}:

let
  darwinModule =
    {
      config,
      lib,
      ...
    }:
    let
      cfg = config.agents;

      casks =
        lib.optional cfg.computerUse.enable "cuadriver"
        ++ lib.optional cfg.desktopApps.antigravity.enable "antigravity"
        ++ lib.optional cfg.desktopApps.chatgpt.enable "chatgpt"
        ++ lib.optional cfg.desktopApps.grokBuild.enable "grok-build-app";
    in
    {
      # --------------------------------------------------------------------------------------------
      # Options
      # --------------------------------------------------------------------------------------------
      options.agents = {
        computerUse.enable = lib.mkEnableOption "CuaDriver macOS computer-use app (Homebrew cask)";

        desktopApps = {
          antigravity.enable = lib.mkEnableOption "Antigravity Desktop app (Homebrew cask)";
          chatgpt.enable = lib.mkEnableOption "ChatGPT desktop app (Homebrew cask)";
          grokBuild.enable = lib.mkEnableOption "Grok Build (formerly Cursor) desktop editor (Homebrew cask)";
        };
      };

      # --------------------------------------------------------------------------------------------
      # Config
      # --------------------------------------------------------------------------------------------
      config = lib.mkIf (casks != [ ]) {
        assertions = [
          {
            assertion = config.homebrew.enable or false;
            message = "agents.nix Darwin modules require homebrew.enable = true";
          }
        ];

        homebrew.casks = casks;
      };
    };
in
{
  default = {
    _class = "darwin";
    _file = "${self}/flake.nix#darwinModules.default";
    key = "${self}/flake.nix#darwinModules.default";
    imports = [ darwinModule ];
  };
}
