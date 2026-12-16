# ==================================================================================================
# Activity Report Module (agents.activity-report)
# ==================================================================================================

{
  flake-catalog,
  sharedModule,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.activity-report;
  package = flake-catalog.packages.${pkgs.stdenv.hostPlatform.system}.activity-report;
  toml = pkgs.formats.toml { };

  workmuxPrefix = config.agents.workmux.settings.worktree_prefix or "workmux-";

  # Workmux worker sessions count as unattended since prompts come from the launching agent.
  workmuxExcludedDirs = lib.optionals (workmuxPrefix != "") [
    "/[^/]+__worktrees/${lib.strings.escapeRegex workmuxPrefix}"
  ];

  excludedDirs = lib.unique (workmuxExcludedDirs ++ cfg.excludedDirs);

  baseSettings = {
    assistants = { inherit (config.agents.resolved.configDirs) claude codex omp; };
  }
  // lib.optionalAttrs (excludedDirs != [ ]) {
    excluded_dirs = excludedDirs;
  }
  // lib.optionalAttrs (cfg.labels != { }) {
    inherit (cfg) labels;
  };
in
{
  imports = [
    sharedModule
    flake-catalog.homeManagerModules.activity-report
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.activity-report = {
    enable = lib.mkEnableOption "activity-report worklog generator";

    excludedDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Regex patterns for project directories excluded from activity reports";
    };

    labels = lib.mkOption {
      type = lib.types.attrsOf toml.type;
      default = { };
      description = "Label rules written to activity-report's [labels] configuration table";
    };

    extraSettings = lib.mkOption {
      type = lib.types.attrsOf toml.type;
      default = { };
      description = "Additional settings recursively merged into activity-report/config.toml";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    programs.activity-report = {
      enable = true;
      inherit package;
      # Managed by agents.skills.
      skillDirectories = [ ];
      settings = lib.recursiveUpdate baseSettings cfg.extraSettings;
    };

    agents.skills.sources = {
      activity-report = lib.mkDefault "${package}/share/skills/activity-report";
    };
  };
}
