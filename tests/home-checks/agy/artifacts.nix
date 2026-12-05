# ==================================================================================================
# Antigravity CLI Home Manager Artifact Checks
# ==================================================================================================

{
  harness,
  fixtures,
}:

let
  inherit (harness) mkArtifactCheck;

  inherit (fixtures)
    agyPackages
    fixtureKey
    explicitExecutable
    managedCfg
    officialState
    managedAuthCfg
    apiState
    apiAuthCfg
    missingKeyState
    missingKeyCfg
    optedOutCfg
    fallbackCfg
    explicitExecutableCfg
    ;

  acpConfig = cfg: cfg.home.file.".acpx/config.json".source;
  fallbackPackage = builtins.head (agyPackages fallbackCfg);
in
mkArtifactCheck {
  name = "agy";
  script = ./check-artifacts.nu;

  buildInputs = [
    officialState
    apiState
    missingKeyState
  ];

  artifacts = {
    inherit explicitExecutable fixtureKey;
    profileAgy = "${managedCfg.home.profileDirectory}/bin/agy";
    instructionsPath = "${managedCfg.xdg.dataHome}/agents-nix/instructions";
    managedAcp = acpConfig managedCfg;
    fallbackAcp = acpConfig fallbackCfg;
    explicitAcp = acpConfig explicitExecutableCfg;
    optOutAcp = acpConfig optedOutCfg;
    optedOutOfficialProfile =
      optedOutCfg.home.file."${optedOutCfg.xdg.stateHome}/agy/profiles/official.env.sh".source;
    managedWrapper = "${managedAuthCfg.programs.antigravity-cli.package}/bin/agy";
    fallbackWrapper = "${fallbackPackage}/bin/agy";
    apiWrapper = "${apiAuthCfg.programs.antigravity-cli.package}/bin/agy";
    missingKeyWrapper = "${missingKeyCfg.programs.antigravity-cli.package}/bin/agy";
  };
}
