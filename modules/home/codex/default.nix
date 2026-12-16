# ==================================================================================================
# Codex Home Manager Module (agents.codex)
# ==================================================================================================

{
  devkit,
  llm-agents,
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
  cfg = config.agents.codex;
  resolved = config.agents.resolved;
  configDir = resolved.configDirs.codex;
  scriptsDir = lib.path.append repoRoot "scripts";
  dk = devkit.lib.mkLib pkgs;
  json = pkgs.formats.json { };

  defaultPlugins = import ./plugins.nix {
    inherit pkgs lib;
  };
in
{
  imports = [
    sharedModule
    ./desktop.nix
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.codex = {
    enable = lib.mkEnableOption "Codex CLI and Home Manager configuration";

    auth = agentsLib.profiles.mkOptions { } // {
      allowedProviders = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional allowlist of provider names exposed to Codex profiles";
      };

      allowedChannels = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Optional allowlist of provider channels exposed to Codex profiles";
      };
    };

    keybindings = lib.mkOption {
      type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
      default = lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
        {
          command = "hotkeyWindow";
          key = "Command+Shift+Space";
        }
      ];
      description = "Codex desktop keybindings merged into keybindings.json";
    };

    finalSettings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      internal = true;
      readOnly = true;
    };
  };

  options.agents.resolved.clientProfiles.codex = agentsLib.profiles.mkClientProfilesOption (
    resolved.resolveProfiles {
      nativeFamily = "gpt";
      inherit (cfg.auth) allowedProviders allowedChannels;
      client = "codex";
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
      codexPackage = llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex;

      profiles = import ./profiles.nix {
        inherit
          config
          pkgs
          lib
          agentsLib
          codexPackage
          ;
      };

      hooks = import ./hooks {
        inherit lib resolved scriptsDir;
      };

      enabledServers = resolved.mcp.enabledServerNames;

      permissions = import ./permissions.nix {
        inherit lib resolved enabledServers;
      };

      mcp = import ./mcp.nix {
        inherit lib resolved;
        inherit (permissions) mcpApprovals;
        inherit enabledServers;
      };

      # --------------------------------------------------------------------------------------------
      # Package wrapper
      # --------------------------------------------------------------------------------------------
      # Home Manager uses the version in the name to select the config layout.
      codexBin = agentsLib.wrapPackage {
        inherit pkgs;
        pkg = codexPackage;
        name = "codex-${lib.getVersion codexPackage}";
        bin = "codex";
        wrapArgs =
          lib.optionals pkgs.stdenv.hostPlatform.isLinux [
            "--suffix"
            "PATH"
            ":"
            (lib.makeBinPath [ pkgs.bubblewrap ])
          ]
          ++ agentsLib.proxy.mkProxyWrapArgs config.agents.proxy;
        inherit (profiles) envVars envFiles;
      };

      # --------------------------------------------------------------------------------------------
      # Config activation
      # --------------------------------------------------------------------------------------------
      baseSettings =
        (import ./settings.nix {
          inherit
            resolved
            hooks
            mcp
            permissions
            ;
        })
        // profiles.settings
        // lib.optionalAttrs (defaultPlugins != { }) {
          plugins = defaultPlugins;
        };

      codexSettings = lib.recursiveUpdate baseSettings cfg.desktop.finalSettings;

      activateConfig = dk.writeNuApplication {
        name = "activate-codex-config";
        text = builtins.readFile (lib.path.append scriptsDir "codex/activate-config.nu");
        runtimeInputs = [ pkgs.coreutils ];
        libDirs = [ dk.nuLib ];
        flags.config = json.generate "activate-codex-config.json" {
          inherit configDir;
          activeProfile = "${profiles.stateDir}/active-profile";
          settings = codexSettings;
          inherit (cfg) keybindings;
        };
      };

      stopStaleDaemon = dk.writeNuApplication {
        name = "stop-stale-codex-daemon";
        text = builtins.readFile (lib.path.append scriptsDir "codex/stop-stale-daemon.nu");
        runtimeInputs = [ codexBin ];
        flags.package = codexPackage;
      };
    in
    lib.mkMerge [
      {
        agents.codex.finalSettings = if cfg.enable then codexSettings else { };
      }

      (lib.mkIf cfg.enable (
        lib.mkMerge [
          profiles.config

          {
            # --------------------------------------------------------------------------------------
            # Program configuration
            # --------------------------------------------------------------------------------------
            programs.codex = {
              enable = true;
              package = codexBin;
              context = resolved.instructions;
            };

            # --------------------------------------------------------------------------------------
            # Configuration files and activation
            # --------------------------------------------------------------------------------------
            home = {
              file = {
                codexRules = {
                  # Separate from default.rules, which Codex rewrites on TUI allowlisting.
                  target = "${configDir}/rules/agents-nix.rules";
                  text = permissions.rules;
                };
              };

              activation = {
                codexMutableConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
                  run ${lib.getExe activateConfig}
                '';

                codexDaemon = lib.hm.dag.entryAfter [ "codexAuthProfile" ] ''
                  run ${lib.getExe stopStaleDaemon}
                '';
              };
            };

            xdg.dataFile = hooks.dataFiles;
          }
        ]
      ))
    ];
}
