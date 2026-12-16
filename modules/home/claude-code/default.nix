# ==================================================================================================
# Claude Code Home Manager Module (agents.claude-code)
# ==================================================================================================

{
  llm-agents,
  flake-catalog,
  agentsLib,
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
  cfg = config.agents.claude-code;
  resolved = config.agents.resolved;
  system = pkgs.stdenv.hostPlatform.system;
  assetsDir = lib.path.append repoRoot "assets";
  scriptsDir = lib.path.append repoRoot "scripts";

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
    flake-catalog.homeManagerModules.statusline
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.claude-code = {
    enable = lib.mkEnableOption "Claude Code";

    auth = profiles.options;

    plugins = {
      lspPlugins = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable language-server plugins from claude-plugins-official";
      };
    };

    statusline = {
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
      claudePackage = llm-agents.packages.${system}.claude-code;

      hooks = import ./hooks {
        inherit
          pkgs
          lib
          resolved
          scriptsDir
          ;
        workmuxPackage = llm-agents.packages.${system}.workmux;
        agentMemoryPackage = flake-catalog.packages.${system}.agent-memory;
      };

      permissionSettings = import ./permissions.nix {
        inherit lib resolved;
        instructionsDir = "${config.xdg.dataHome}/agents-nix/instructions";
        enabledServers = enabledMcpServers;
      };

      plugins = import ./plugins.nix {
        inherit lib;
        pluginsCfg = cfg.plugins;
      };

      statuslineProgram = import ./statusline.nix {
        inherit
          lib
          agentsLib
          resolved
          ;
        statuslinePackage = flake-catalog.packages.${system}.statusline;
        statuslineCfg = cfg.statusline;
      };

      # --------------------------------------------------------------------------------------------
      # Package wrapper
      # --------------------------------------------------------------------------------------------
      wrapArgs = profiles.wrapArgs ++ agentsLib.proxy.mkProxyWrapArgs config.agents.proxy;

      claudeCodeBin = agentsLib.wrapPackage {
        inherit pkgs;
        pkg = claudePackage;
        name = "claude-code-${claudePackage.version or "wrapped"}";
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
        (builtins.readFile (lib.path.append assetsDir "instructions/claude-code.md"))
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
