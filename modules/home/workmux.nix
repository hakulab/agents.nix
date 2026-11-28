# ==================================================================================================
# Workmux Agent Orchestration Module (agents.workmux)
# ==================================================================================================

{
  llm-agents,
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
  cfg = config.agents.workmux;
  llmAgentsPackages = llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  yaml = pkgs.formats.yaml { };

  configFile = yaml.generate "workmux-config.yaml" cfg.settings;

  # ------------------------------------------------------------------------------------------------
  # Codex hooks
  # ------------------------------------------------------------------------------------------------
  mkCommandHook = command: [
    {
      hooks = [
        {
          type = "command";
          inherit command;
        }
      ];
    }
  ];

  # Mirror upstream resources/codex/hooks/workmux-status.json to avoid IFD.
  workmuxCodexHooks = {
    SessionStart = [
      {
        matcher = "startup|resume|clear";
        hooks = [
          {
            type = "command";
            command = "workmux register-agent";
          }
        ];
      }
    ];

    UserPromptSubmit = mkCommandHook "workmux set-window-status working";
    PermissionRequest = mkCommandHook "workmux set-window-status waiting";
    PostToolUse = mkCommandHook "workmux set-window-status working";
    SubagentStart = mkCommandHook "workmux set-window-status working";
    SubagentStop = mkCommandHook "workmux set-window-status working";
    Stop = mkCommandHook "workmux set-window-status done";
  };

  # ------------------------------------------------------------------------------------------------
  # Antigravity CLI hooks
  # ------------------------------------------------------------------------------------------------
  mkAgyCommandHook = command: [
    {
      type = "command";
      command = "${command} >/dev/null && printf '{}'";
    }
  ];

  workmuxAgyHooks = {
    SessionStart = mkAgyCommandHook "workmux register-agent";
    PreInvocation = mkAgyCommandHook "workmux set-window-status working";
    Stop = mkAgyCommandHook "workmux set-window-status done";
  };

  # ------------------------------------------------------------------------------------------------
  # Bundled skills
  # ------------------------------------------------------------------------------------------------
  workmuxSkills = [
    "coordinator"
    "merge"
    "rebase"
    "workmux"
    "worktree"
  ];

  workmuxSkillFiles = lib.genAttrs' workmuxSkills (
    name:
    lib.nameValuePair ".agents/skills/${name}" {
      source = "${cfg.package}/share/skills/workmux/${name}";
    }
  );
in
{
  imports = [ sharedModule ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.workmux = {
    enable = lib.mkEnableOption "Workmux agent orchestration";

    package = lib.mkOption {
      type = lib.types.package;
      default = llmAgentsPackages.workmux;
      description = "Package providing the workmux CLI and bundled skills";
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = yaml.type;
        options = {
          nerdfont = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Use Nerd Font icons in Workmux status output";
          };

          status_format = lib.mkOption {
            type = lib.types.either lib.types.bool lib.types.str;
            default = false;
            description = "tmux window status format override, or false to keep theme formatting";
          };

          worktree_prefix = lib.mkOption {
            type = lib.types.str;
            default = "workmux-";
            description = "Prefix added to Workmux-managed worktree directories";
          };
        };
      };
      default = { };
      description = "Settings written to workmux/config.yaml in the XDG config directory";
    };

    installSkills = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install bundled Workmux skills under ~/.agents/skills";
    };

    installCodexHooks = lib.mkOption {
      type = lib.types.bool;
      default = config.agents.codex.enable or false;
      description = "Install Workmux status hooks into Codex";
    };

    installAgyHooks = lib.mkOption {
      type = lib.types.bool;
      default = config.agents.agy.enable or false;
      description = "Install Workmux status hooks into Antigravity CLI";
    };

    installOmpExtension = lib.mkOption {
      type = lib.types.bool;
      default = config.agents.omp.enable or false;
      description = "Install the Workmux status extension for Oh My Pi";
    };

    tmuxIntegration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Add Workmux status to Catppuccin tmux windows and bind the dashboard popup";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        home.packages = [ cfg.package ];

        home.file =
          lib.optionalAttrs cfg.installSkills workmuxSkillFiles
          // lib.optionalAttrs cfg.installOmpExtension {
            ".omp/agent/extensions/workmux-status.ts".source =
              "${cfg.package.src}/resources/omp/extensions/workmux-status.ts";
          };

        xdg.configFile."workmux/config.yaml".source = configFile;
      }

      (lib.optionalAttrs (lib.hasAttrByPath [ "agents" "codex" "hooks" "extraEvents" ] options) {
        agents.codex.hooks.extraEvents = lib.mkIf cfg.installCodexHooks workmuxCodexHooks;
      })

      (lib.optionalAttrs (lib.hasAttrByPath [ "agents" "agy" "hooks" "extraGroups" ] options) {
        agents.agy.hooks.extraGroups = lib.mkIf cfg.installAgyHooks {
          workmux = workmuxAgyHooks;
        };
      })

      (lib.mkIf cfg.tmuxIntegration {
        programs.tmux.extraConfig = lib.mkBefore ''
          set -ag @catppuccin_window_text "#{?@workmux_status, #{@workmux_status},}"
          set -ag @catppuccin_window_current_text "#{?@workmux_status, #{@workmux_status},}"
          bind g display-popup -EE -w 90% -h 90% 'workmux dashboard'
        '';
      })
    ]
  );
}
