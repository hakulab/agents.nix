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
  configDir = resolved.configDirs.agy;
  dk = devkit.lib.mkLib pkgs;
  json = pkgs.formats.json { };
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

    hooks = {
      autoFormat = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable the PostToolUse auto-format hook";
        };
      };

      commentGate = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable the PreToolUse comment-gate hook when modelCall is enabled";
        };
      };

      completeness = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable the Stop completeness hook when modelCall is enabled";
        };

        model = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Override model ID used by the completeness hook";
        };
      };

      notify = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable desktop notifications for Stop hooks";
        };
      };

      extraEvents = lib.mkOption {
        type = lib.types.attrsOf (lib.types.listOf (lib.types.attrsOf lib.types.anything));
        default = { };
        description = "Additional hook event handlers merged into the managed Antigravity CLI hook group";
      };

      extraGroups = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
        default = { };
        description = "Additional named hook groups merged into ~/.gemini/config/hooks.json";
      };
    };

    extraInstructions = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Additional Markdown instructions appended to ~/.gemini/AGENTS.md";
    };

    extraSettings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "Extra settings recursively merged into the managed Antigravity CLI settings";
    };

    agents = {
      enabledAgents = resolved.agentRoleOptions.mkEnabledAgentsOption {
        description = "Custom agents to enable for Antigravity CLI";
      };
    };

    mcp = agentsLib.mcp.mkMcpOptions {
      default = resolved.mcp.serverNames;
      description = "Antigravity CLI MCP servers";
    };

    desktop = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = pkgs.stdenv.isDarwin;
        description = "Provision Antigravity Desktop configuration in ~/.gemini/config/config.json";
      };

      userSettings = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Overrides recursively merged onto default Antigravity Desktop userSettings";
      };

      plugins = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            options.enabled = lib.mkOption {
              type = lib.types.bool;
              description = "Whether this Antigravity Desktop plugin is enabled";
            };
          }
        );
        default = {
          swarm.enabled = true;
        };
        description = "Antigravity Desktop plugin enablement table merged into config.json";
      };

      extraConfig = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Additional top-level fields recursively merged into config.json";
      };
    };

    statusline = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable statusline integration";
      };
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
      enabledServers = resolved.mcp.computeEnabledServers cfg.mcp;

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
        hooksCfg = cfg.hooks;
      };

      combinedInstructions = agentsLib.prompts.joinSections [
        resolved.instructions
        cfg.extraInstructions
      ];

      mcp = import ./mcp.nix {
        inherit lib resolved enabledServers;
      };

      defaultStatuslineModels = agentsLib.models.statuslineModels resolved.modelCatalog;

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

      desktopDefaults = import ./desktop.nix {
        inherit permissionSettings;
      };

      desktopUserSettings = lib.recursiveUpdate desktopDefaults cfg.desktop.userSettings;

      desktopConfig = lib.recursiveUpdate (
        {
          userSettings = desktopUserSettings;
        }
        // lib.optionalAttrs (cfg.desktop.plugins != { }) {
          inherit (cfg.desktop) plugins;
        }
      ) cfg.desktop.extraConfig;

      activateConfig = dk.writeNuApplication {
        name = "activate-agy-config";
        text = builtins.readFile (scriptsDir + "/agy/activate-config.nu");
        runtimeInputs = [ pkgs.coreutils ];
        libDirs = [ nuModules ];
        flags.config = json.generate "activate-agy-config.json" {
          inherit configDir;
          config = desktopConfig;
        };
      };
    in
    lib.mkIf cfg.enable (
      lib.mkMerge [
        profiles.config

        {
          agents = {
            agy.mcp.disabledServers = resolved.mcp.disabledServers;
            skills.targets.agy = lib.mkDefault true;
          };

          programs = {
            antigravity-cli = {
              enable = true;
              package = agyPackage;
              mcpServers = mcp.serversConfig;
              context.AGENTS = lib.mkIf (combinedInstructions != "") combinedInstructions;
            };

            statusline = lib.mkIf cfg.statusline.enable {
              enable = lib.mkDefault true;
              settings.models = lib.mapAttrs (_: lib.mkDefault) defaultStatuslineModels;
            };
          };

          home = {
            file = agents.homeFiles // hooks.homeFiles;

            activation = lib.mkIf cfg.desktop.enable {
              agyMutableConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
                run ${lib.getExe activateConfig}
              '';
            };
          };

          xdg.dataFile = hooks.dataFiles;
        }
      ]
    );
}
