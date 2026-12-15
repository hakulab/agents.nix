# ==================================================================================================
# OMP Home Manager Module (agents.omp)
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
  cfg = config.agents.omp;
  resolved = config.agents.resolved;
  inherit (resolved) instructions;

  extensions = import ./extensions {
    inherit pkgs;
  };

  profiles = import ./profiles.nix {
    inherit
      config
      pkgs
      lib
      agentsLib
      ;
  };
in
{
  imports = [
    sharedModule
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.omp = {
    enable = lib.mkEnableOption "Oh My Pi (omp) coding agent";

    package = lib.mkOption {
      type = lib.types.package;
      default = llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.omp;
      defaultText = lib.literalExpression "inputs.llm-agents.packages.\${system}.omp";
      description = "Oh My Pi package to wrap and install";
    };

    auth = profiles.options;

    extensions = {
      telegram = {
        enable = lib.mkEnableOption "omp-telegram extension";

        package = lib.mkOption {
          type = lib.types.package;
          default = extensions.telegram;
          defaultText = lib.literalExpression "pkgs.fetchFromGitHub { ... }";
          description = "Source package for the omp-telegram extension";
        };

        botTokenFile = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Runtime file path containing the Telegram bot token";
        };
      };
    };

    extraEnvFiles = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Extra environment variables loaded from runtime file paths when launching omp";
    };
  };

  options.agents.resolved.clientProfiles.omp = agentsLib.profiles.mkClientProfilesOption (
    resolved.resolveProfiles {
      nativeFamily = "gpt";
      client = "omp";
    }
  );

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable (
    let
      json = pkgs.formats.json { };
      yaml = pkgs.formats.yaml { };

      agentMemoryEnabled = config.agents.agent-memory.enable or false;
      agentMemoryPackage =
        config.agents.agent-memory.package
          or flake-catalog.packages.${pkgs.stdenv.hostPlatform.system}.agent-memory;

      # --------------------------------------------------------------------------------------------
      # Submodule outputs
      # --------------------------------------------------------------------------------------------
      agents = import ./agents.nix {
        inherit lib resolved;
        enabledAgents = builtins.attrNames resolved.agentRoles;
      };

      mcp = import ./mcp.nix {
        inherit lib resolved;
        selectedServers = resolved.mcp.enabledServerNames;
      };

      settingsConfigFile = yaml.generate "omp-settings.yml" (import ./settings.nix { inherit resolved; });

      permissionConfigFile = yaml.generate "omp-permissions.yml" (import ./permissions.nix);

      # --------------------------------------------------------------------------------------------
      # Package wrapper
      # --------------------------------------------------------------------------------------------
      wrapArgs = [
        "--prefix"
        "PATH"
        ":"
        (lib.makeBinPath [
          pkgs.bun
          pkgs.poppler-utils
        ])
      ]
      ++ agentsLib.proxy.mkProxyWrapArgs config.agents.proxy
      ++ [
        "--add-flags"
        "--config ${settingsConfigFile}"

        "--add-flags"
        "--config ${permissionConfigFile}"
      ];

      envVars =
        profiles.envVars
        // lib.optionalAttrs (config.agents.browser.chromiumPackage != null) {
          PUPPETEER_EXECUTABLE_PATH = lib.getExe config.agents.browser.chromiumPackage;
        };

      envFiles =
        lib.optionalAttrs (cfg.extensions.telegram.enable && cfg.extensions.telegram.botTokenFile != null) {
          TELEGRAM_BOT_TOKEN = cfg.extensions.telegram.botTokenFile;
        }
        // cfg.extraEnvFiles;

      ompBin = agentsLib.wrapPackage {
        inherit pkgs;
        pkg = cfg.package;
        bin = "omp";
        inherit wrapArgs envVars envFiles;
      };
    in
    lib.mkMerge [
      profiles.config

      {
        # ------------------------------------------------------------------------------------------
        # Packages and configuration files
        # ------------------------------------------------------------------------------------------
        home = {
          packages = [
            ompBin
          ];

          file = {
            ".omp/agent/AGENTS.md".text = instructions;

            ".omp/agent/WATCHDOG.md".text = builtins.readFile (
              repoRoot + "/assets/instructions/omp-watchdog.md"
            );

            ".omp/agent/mcp.json".source = json.generate "omp-mcp.json" { mcpServers = mcp.serversConfig; };

            ".omp/agent/extensions/file-formatter.ts".source =
              pkgs.replaceVars (repoRoot + "/scripts/omp/file-formatter.ts")
                {
                  fileFormatter = lib.getExe config.agents.hooks.fileFormatterPackage;
                };
          }
          // lib.optionalAttrs agentMemoryEnabled {
            ".omp/agent/extensions/agent-memory.ts".source =
              pkgs.replaceVars (lib.path.append repoRoot "scripts/omp/agent-memory.ts")
                {
                  agentMemory = lib.getExe agentMemoryPackage;
                };
          }
          // lib.optionalAttrs cfg.extensions.telegram.enable {
            ".omp/agent/extensions/omp-telegram".source = cfg.extensions.telegram.package;
          }
          // agents.homeFiles;
        };
      }
    ]
  );
}
