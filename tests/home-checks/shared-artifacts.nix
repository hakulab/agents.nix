# ==================================================================================================
# Shared Module Rendered Artifact Check
# ==================================================================================================

{
  harness,
}:

let
  inherit (harness) evalHome mkArtifactCheck;

  cuaCfg = evalHome {
    agents.mcp.presets.cuaDriver.enable = true;
  };
in
mkArtifactCheck {
  name = "shared";
  script = ./check-shared-artifacts.nu;

  artifacts = {
    cuaWrapper = cuaCfg.agents.resolved.mcp.servers.cuaDriver.command;
  };
}
