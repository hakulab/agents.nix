# ==================================================================================================
# Claude Code Rendered Artifact Check
# ==================================================================================================

{
  harness,
  fixtures,
}:

let
  inherit (harness) homeDirectory mkArtifactCheck;
  inherit (fixtures) fullCfg minimalHooksAndNoStatuslineCfg edgeCasesCfg;

  settingsFile = cfg: cfg.home.file.".claude/settings.json".source;
  profileDir = cfg: name: cfg.home.file."${cfg.xdg.stateHome}/claude-code/profiles/${name}.d".source;
in
mkArtifactCheck {
  name = "claude-code";
  script = ./check-artifacts.nu;
  env.HOME_DIRECTORY = homeDirectory;

  artifacts = {
    settings = settingsFile fullCfg;
    minimalSettings = settingsFile minimalHooksAndNoStatuslineCfg;
    wrapper = "${fullCfg.programs.claude-code.package}/bin/claude";
    profiles = {
      gateway = profileDir fullCfg "gw-claude";
      alternate = profileDir fullCfg "gw-alt";
      oauth = profileDir fullCfg "official-token";
      custom = profileDir edgeCasesCfg "custom";
    };
  };
}
