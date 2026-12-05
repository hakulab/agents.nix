# ==================================================================================================
# Claude Code Home Manager Module (agents.claude-code)
# ==================================================================================================

{
  llm-agents,
  statusline,
  agentsLib,
  repoRoot,
  sharedModule,
}:

let
  assetsDir = repoRoot + "/assets";
  scriptsDir = repoRoot + "/scripts";
in
{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.claude-code;
  resolved = config.agents.resolved;
  system = pkgs.stdenv.hostPlatform.system;

  enabledMcpServers = resolved.mcp.enabledServerNames;

  mcp = import ./mcp.nix {
    inherit pkgs resolved;
    enabledServers = enabledMcpServers;
  };

  # `--mcp-config` is variadic, so only the `=` form keeps it from swallowing the prompt.
  mcpFlag = "--mcp-config=${mcp.configFile}";

  profiles = import ./profiles.nix {
    inherit
      config
      pkgs
      lib
      agentsLib
      scriptsDir
      mcpFlag
      ;
  };
in
{
  imports = [
    sharedModule
    statusline.homeManagerModules.default
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.claude-code = {
    enable = lib.mkEnableOption "Claude Code";

    package = lib.mkOption {
      type = lib.types.package;
      default = llm-agents.packages.${system}.claude-code;
      defaultText = lib.literalExpression "llm-agents.packages.\${system}.claude-code";
      description = "Base Claude Code package to wrap";
    };

    auth = profiles.options;

    agents = {
      enabledAgents = resolved.agentRoleOptions.mkEnabledAgentsOption {
        description = "Custom agents enabled for Claude Code";
      };
    };

    plugins = {
      lspPlugins = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable language-server plugins from claude-plugins-official";
      };
    };

    statusline = {
      package = lib.mkOption {
        type = lib.types.package;
        default = statusline.packages.${system}.statusline;
        defaultText = lib.literalExpression "statusline.packages.\${system}.statusline";
        description = "Package providing the statusline binary";
      };

      costSources = lib.mkOption {
        type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
        default = [ ];
        description = "External cost source entries written to statusline settings";
      };
    };
  };

  options.agents.resolved.clientProfiles.claude-code = agentsLib.profiles.mkClientProfilesOption (
    resolved.resolveProfiles {
      nativeFamily = "claude";
      client = "claude-code";
      inherit (cfg.auth) enabledProfiles;
    }
  );

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable (
    let
      json = pkgs.formats.json { };

      # --------------------------------------------------------------------------------------------
      # Subsystem assembly
      # --------------------------------------------------------------------------------------------
      workmuxEnabled = config.agents.workmux.enable or false;

      hooks = import ./hooks {
        inherit
          pkgs
          lib
          agentsLib
          resolved
          scriptsDir
          ;
        workmuxPackage = config.agents.workmux.package or llm-agents.packages.${system}.workmux;
      };

      permissionSettings = import ./permissions.nix {
        inherit lib resolved;
        instructionsDir = "${config.agents.dataDir}/instructions";
        enabledServers = enabledMcpServers;
      };

      plugins = import ./plugins.nix {
        inherit lib workmuxEnabled;
        pluginsCfg = cfg.plugins;
      };

      statuslineProgram = import ./statusline.nix {
        inherit
          lib
          agentsLib
          resolved
          ;
        statuslineCfg = cfg.statusline;
      };

      # --------------------------------------------------------------------------------------------
      # Package wrapper
      # --------------------------------------------------------------------------------------------
      wrapArgs = profiles.wrapArgs ++ agentsLib.proxy.mkProxyWrapArgs config.agents.proxy;

      claudeCodeBin = agentsLib.wrapPackage {
        inherit pkgs;
        pkg = cfg.package;
        name = "claude-code-${cfg.package.version or "wrapped"}";
        bin = "claude";
        inherit wrapArgs;
        envVars = {
          # Restores the upstream default, since nixpkgs narrows it to `system`, which loads only a
          # few Keychain roots in macOS SSH sessions.
          CLAUDE_CODE_CERT_STORE = "bundled,system";

          # The marketplaces are declared in settings, so the built-in snapshot install duplicates
          # their clone and fails when `downloads.claude.ai` is unreachable.
          CLAUDE_CODE_DISABLE_OFFICIAL_MARKETPLACE_AUTOINSTALL = "1";
        };
      };

      # --------------------------------------------------------------------------------------------
      # Configuration files
      # --------------------------------------------------------------------------------------------
      settingsJson = json.generate "claude-code-settings.json" (
        import ./settings.nix {
          inherit
            resolved
            hooks
            permissionSettings
            plugins
            ;
          profileSettings = profiles.settings;
        }
        // {
          "$schema" = "https://json.schemastore.org/claude-code-settings.json";
        }
      );

      # Editor file watchers resolve symlinks and watch the parent directory, which must not be
      # /nix/store itself.
      configFiles = pkgs.runCommand "claude-code-config" { } ''
        set -euo pipefail
        mkdir -p "$out"
        cp ${lib.escapeShellArg settingsJson} "$out/settings.json"
      '';

      claudeMdText = agentsLib.prompts.joinSections [
        resolved.instructions
        (builtins.readFile (assetsDir + "/instructions/claude-code.md"))
      ];
    in
    lib.mkMerge [
      profiles.config

      {
        # ------------------------------------------------------------------------------------------
        # Program configuration
        # ------------------------------------------------------------------------------------------
        programs = {
          claude-code = {
            enable = true;
            package = claudeCodeBin;
          };

          statusline = statuslineProgram;
        };

        # ------------------------------------------------------------------------------------------
        # Configuration files
        # ------------------------------------------------------------------------------------------
        home.file = {
          ".claude/CLAUDE.md".text = claudeMdText;
          ".claude/settings.json".source = "${configFiles}/settings.json";
        };

        xdg.dataFile = hooks.dataFiles;
      }
    ]
  );
}
