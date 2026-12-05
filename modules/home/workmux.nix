# ==================================================================================================
# Workmux Agent Orchestration Module (agents.workmux)
# ==================================================================================================

{
  llm-agents,
  sharedModule,
}:

{
  config,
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
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    home.file =
      workmuxSkillFiles
      // lib.optionalAttrs (config.agents.omp.enable or false) {
        ".omp/agent/extensions/workmux-status.ts".source =
          "${cfg.package.src}/resources/omp/extensions/workmux-status.ts";
      };

    xdg.configFile."workmux/config.yaml".source = configFile;

    programs.tmux.extraConfig = lib.mkBefore ''
      set -ag @catppuccin_window_text "#{?@workmux_status, #{@workmux_status},}"
      set -ag @catppuccin_window_current_text "#{?@workmux_status, #{@workmux_status},}"
      bind g display-popup -EE -w 90% -h 90% 'workmux dashboard'
    '';
  };
}
