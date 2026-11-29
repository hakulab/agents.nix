# ==================================================================================================
# OMP Home Manager Artifact Checks
# ==================================================================================================

{
  harness,
  fixtures,
}:

let
  inherit (harness) mkArtifactCheck;
  inherit (fixtures) findPackageNamed combinedCfg;

  stateDir = "${combinedCfg.xdg.stateHome}/omp";
in
mkArtifactCheck {
  name = "omp";
  script = ./check-artifacts.nu;

  artifacts = {
    workClaudeProfile = combinedCfg.home.file."${stateDir}/profiles/work-claude.config.yml".source;
    modelsActivation = combinedCfg.home.activation.ompModelsYaml.data;
    ompWrapper = "${findPackageNamed "omp" combinedCfg.home.packages}/bin/omp";
    ompSwitch = "${findPackageNamed "omp-switch" combinedCfg.home.packages}/bin/omp-switch";
  };
}
