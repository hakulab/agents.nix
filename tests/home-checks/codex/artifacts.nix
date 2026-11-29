# ==================================================================================================
# Codex Home Manager Artifact Checks
# ==================================================================================================

{
  lib,
  harness,
  fixtures,
}:

let
  inherit (harness) mkArtifactCheck;
  inherit (fixtures) fullCfg;

  stateDir = "${fullCfg.xdg.stateHome}/codex";
  profileFile = name: fullCfg.home.file."${stateDir}/profiles/${name}.config.toml".source;
  codexSwitch = lib.findFirst (pkg: lib.getName pkg == "codex-switch") null fullCfg.home.packages;
in
mkArtifactCheck {
  name = "codex";
  script = ./check-artifacts.nu;

  artifacts = {
    gwGptProfile = profileFile "gw-gpt";
    gwLocalProfile = profileFile "gw-local";
    codexSwitch = lib.getExe codexSwitch;
  };
}
