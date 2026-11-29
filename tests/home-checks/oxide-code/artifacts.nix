# ==================================================================================================
# oxide-code Home Manager Artifact Checks
# ==================================================================================================

{
  harness,
  fixtures,
}:

let
  inherit (harness) mkArtifactCheck;

  inherit (fixtures)
    oxPackage
    officialState
    officialAuthCfg
    gwState
    gwAuthCfg
    missingKeyState
    missingKeyCfg
    ;
in
mkArtifactCheck {
  name = "oxide-code";
  script = ./check-artifacts.nu;

  buildInputs = [
    officialState
    gwState
    missingKeyState
  ];

  artifacts = {
    officialWrapper = "${oxPackage officialAuthCfg}/bin/ox";
    gwWrapper = "${oxPackage gwAuthCfg}/bin/ox";
    missingKeyWrapper = "${oxPackage missingKeyCfg}/bin/ox";
  };
}
