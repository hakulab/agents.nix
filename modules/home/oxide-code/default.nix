# ==================================================================================================
# Oxide Code Home Manager Module (agents.oxide-code)
# ==================================================================================================

{
  flake-catalog,
  agentsLib,
  sharedModule,
}:

{
  config,
  options,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.oxide-code;
  resolved = config.agents.resolved;
in
{
  imports = [
    sharedModule
    flake-catalog.homeManagerModules.oxide-code
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.oxide-code = {
    enable = lib.mkEnableOption "Oxide Code (ox) coding agent";

    auth = agentsLib.profiles.mkOptions {
      defaultProfile = "openai-codex";
    };
  };

  options.agents.resolved.clientProfiles.oxide-code = agentsLib.profiles.mkClientProfilesOption (
    resolved.resolveProfiles {
      predicate = _: profile: (profile.provider or null) != null;
      nativeProfiles = {
        openai-codex = "gpt";
      };
      client = "oxide-code";
    }
  );

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable (
    let
      toml = pkgs.formats.toml { };

      # --------------------------------------------------------------------------------------------
      # Subsystem assembly
      # --------------------------------------------------------------------------------------------
      agentMemoryEnabled = config.agents.agent-memory.enable or false;
      workmuxEnabled = config.agents.workmux.enable or false;

      # oxide-code uses ox-plugin-memory natively when defaultPlugins.memory is enabled, so skip
      # the duplicate agentMemory MCP server.
      enabledMcpServers =
        if config.programs.oxide-code.defaultPlugins.memory then
          lib.remove "agentMemory" resolved.mcp.enabledServerNames
        else
          resolved.mcp.enabledServerNames;

      mcp = import ./mcp.nix {
        inherit lib resolved;
        enabledServers = enabledMcpServers;
      };

      profiles = import ./profiles.nix {
        inherit
          config
          pkgs
          lib
          agentsLib
          ;
      };

      hooks = import ./hooks {
        inherit
          lib
          resolved
          workmuxEnabled
          ;
      };

      # --------------------------------------------------------------------------------------------
      # Package wrapper
      # --------------------------------------------------------------------------------------------
      # Wrap the upstream module's bare ox default so defaultPlugins and ox-resources stay
      # independent of the bundled flake-catalog package.
      oxBin = agentsLib.wrapPackage {
        inherit pkgs;
        pkg = options.programs.oxide-code.package.default;
        bin = "ox";
        wrapArgs = agentsLib.proxy.mkProxyWrapArgs config.agents.proxy;
      };

      # --------------------------------------------------------------------------------------------
      # Configuration
      # --------------------------------------------------------------------------------------------
      oxConfig = {
        tui.preset = "nerd";
      }
      // lib.optionalAttrs agentMemoryEnabled {
        sandbox.writable_paths = [ "$XDG_DATA_HOME/agent-memory" ];
      }
      // lib.optionalAttrs (profiles.providersConfig != { }) {
        providers = profiles.providersConfig;
      }
      // lib.optionalAttrs (profiles.modelsConfig != { }) {
        models = profiles.modelsConfig;
      }
      // lib.optionalAttrs (profiles.profilesConfig != { }) {
        profiles = profiles.profilesConfig;
      }
      // lib.optionalAttrs (mcp.mcpConfig != { }) {
        mcp = mcp.mcpConfig;
      }
      // lib.optionalAttrs (hooks.entries != [ ]) {
        hooks = hooks.entries;
      };
    in
    lib.mkMerge [
      profiles.config

      {
        # ------------------------------------------------------------------------------------------
        # Program configuration
        # ------------------------------------------------------------------------------------------
        programs.oxide-code = {
          enable = true;
          package = lib.mkIf config.agents.proxy.enable (lib.mkDefault oxBin);
          settings = oxConfig;
        };

        # ------------------------------------------------------------------------------------------
        # Configuration files
        # ------------------------------------------------------------------------------------------
        xdg = {
          configFile =
            lib.optionalAttrs (resolved.instructions != "") {
              "ox/AGENTS.md".text = resolved.instructions;
            }
            // lib.optionalAttrs (profiles.modelEntries != [ ]) {
              "ox/models.toml".source = toml.generate "ox-models.toml" {
                models = profiles.modelEntries;
              };
            };

          dataFile = hooks.dataFiles;
        };
      }
    ]
  );
}
