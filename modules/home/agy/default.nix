# ==================================================================================================
# Antigravity CLI Home Manager Module (agents.agy)
# ==================================================================================================

{
  devkit,
  llm-agents,
  statusline,
  agentsLib,
  nuModules,
  repoRoot,
  sharedModule,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.agy;
  inherit (config.agents) providers resolved;
  scriptsDir = repoRoot + "/scripts";
  system = pkgs.stdenv.hostPlatform.system;

  isSupportedProfile =
    name: profile:
    let
      provider = providers.${profile.provider} or { };
    in
    profile.family == "gemini"
    && profile.oauthTokenFile == null
    && (
      if profile.provider == null then
        name == "official"
      else
        agentsLib.profiles.apiKeyFileFor provider "agy" != null
        && (
          provider.apiUrls ? gemini
          || provider.baseUrl == "https://generativelanguage.googleapis.com"
          || (provider.baseUrl == null && provider.apiUrls == { })
        )
    );
in
{
  imports = [
    sharedModule
    statusline.homeManagerModules.default
    (import ./desktop.nix {
      inherit
        devkit
        nuModules
        scriptsDir
        ;
    })
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.agy = {
    enable = lib.mkEnableOption "Antigravity CLI and Home Manager configuration";

    package = lib.mkOption {
      type = lib.types.package;
      default = llm-agents.packages.${system}.antigravity-cli;
      defaultText = lib.literalExpression "llm-agents.packages.\${system}.antigravity-cli";
      description = "Antigravity CLI package to install";
    };

    auth = agentsLib.profiles.mkOptions { };

    agents = {
      enabledAgents = resolved.agentRoleOptions.mkEnabledAgentsOption {
        description = "Custom agents to enable for Antigravity CLI";
      };
    };

    permissionSettings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      internal = true;
      readOnly = true;
    };
  };

  options.agents.resolved.clientProfiles.agy = agentsLib.profiles.mkClientProfilesOption (
    resolved.resolveProfiles {
      predicate = isSupportedProfile;
      client = "agy";
      nativeFamily = "gemini";
      inherit (cfg.auth) enabledProfiles;
    }
  );

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config =
    let
      # --------------------------------------------------------------------------------------------
      # Submodule assembly
      # --------------------------------------------------------------------------------------------
      enabledServers = resolved.mcp.enabledServerNames;

      permissionSettings = import ./permissions.nix {
        inherit
          config
          lib
          agentsLib
          enabledServers
          ;
      };

      profiles = import ./profiles.nix {
        inherit
          config
          pkgs
          lib
          agentsLib
          repoRoot
          permissionSettings
          ;
      };

      agents = import ./agents.nix {
        inherit lib resolved;
        inherit (cfg.agents) enabledAgents;
      };

      hooks = import ./hooks {
        inherit
          pkgs
          lib
          resolved
          scriptsDir
          ;
        workmuxEnabled = config.agents.workmux.enable or false;
      };

      mcp = import ./mcp.nix {
        inherit lib resolved enabledServers;
      };

      defaultStatuslineModels = agentsLib.models.statuslineModels resolved.modelCatalog;

      # --------------------------------------------------------------------------------------------
      # Package wrapper
      # --------------------------------------------------------------------------------------------
      clipboardPackages = lib.optional pkgs.stdenv.isLinux pkgs.wl-clipboard ++ [ pkgs.xclip ];

      agyPackage = agentsLib.wrapPackage {
        inherit pkgs;
        pkg = cfg.package;
        bin = "agy";
        wrapArgs =
          profiles.wrapArgs
          ++ [
            "--suffix"
            "PATH"
            ":"
            (lib.makeBinPath clipboardPackages)
          ]
          ++ agentsLib.proxy.mkProxyWrapArgs config.agents.proxy;
      };
    in
    lib.mkIf cfg.enable (
      lib.mkMerge [
        profiles.config

        {
          agents.agy.permissionSettings = permissionSettings;

          programs = {
            antigravity-cli = {
              enable = true;
              package = agyPackage;
              mcpServers = mcp.serversConfig;
              context.AGENTS = lib.mkIf (resolved.instructions != "") resolved.instructions;
            };

            statusline = {
              enable = lib.mkDefault true;
              settings.models = lib.mapAttrs (_: lib.mkDefault) defaultStatuslineModels;
            };
          };

          home.file = agents.homeFiles // hooks.homeFiles;

          xdg.dataFile = hooks.dataFiles;
        }
      ]
    );
}
