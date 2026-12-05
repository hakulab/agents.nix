# ==================================================================================================
# Shared Module Rendered Artifact Check
# ==================================================================================================

{
  harness,
}:

let
  inherit (harness) evalHome mkArtifactCheck;

  cuaDefaultCfg = evalHome {
    agents.mcp.presets.cuaDriver.enable = true;
  };

  cuaCustomCfg = evalHome {
    agents.mcp.presets.cuaDriver = {
      enable = true;
      executable = "/opt/custom/cua-driver";
    };
  };
in
mkArtifactCheck {
  name = "shared";
  script = ./check-shared-artifacts.nu;

  artifacts = {
    cuaDefaultWrapper = cuaDefaultCfg.agents.resolved.mcp.servers.cuaDriver.command;
    cuaCustomWrapper = cuaCustomCfg.agents.resolved.mcp.servers.cuaDriver.command;
  };
}
