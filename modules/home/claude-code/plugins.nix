# ==================================================================================================
# Claude Code Plugins
# ==================================================================================================

{
  lib,
  pluginsCfg,
  workmuxEnabled,
}:

let
  lspEnabledPlugins = lib.optionalAttrs pluginsCfg.lspPlugins {
    "clangd-lsp@claude-plugins-official" = true;
    "gopls-lsp@claude-plugins-official" = true;
    "pyright-lsp@claude-plugins-official" = true;
    "rust-analyzer-lsp@claude-plugins-official" = true;
    "typescript-lsp@claude-plugins-official" = true;
  };

  enabledPlugins =
    lspEnabledPlugins
    // {
      "skill-creator@claude-plugins-official" = true;
    }
    // lib.optionalAttrs workmuxEnabled {
      "workmux-status@workmux" = true;
    };

  marketplaces = {
    claude-plugins-official = "anthropics/claude-plugins-official";
  }
  // lib.optionalAttrs workmuxEnabled {
    workmux = "raine/workmux";
  };

  extraKnownMarketplaces = lib.mapAttrs (_: repo: {
    source = {
      source = "github";
      inherit repo;
    };
  }) marketplaces;
in
{
  inherit enabledPlugins extraKnownMarketplaces;
}
