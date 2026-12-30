# ==================================================================================================
# Oxide Code ACP Adapter (agents.acp.oxideCodeAdapter)
# ==================================================================================================

{
  config,
  pkgs,
  lib,
  agentsLib,
  flakeCatalogPackages,
  profileBin,
  programPackage,
}:

let
  adapterCfg = config.agents.acp.oxideCodeAdapter;

  defaultExecutable =
    if programPackage (config.programs.oxide-code or { }) != null then profileBin "ox" else null;

  needsOxPackage = adapterCfg.executable == null && defaultExecutable == null;

  package =
    if config.agents.proxy.enable then
      agentsLib.wrapPackage {
        inherit pkgs;
        pkg = flakeCatalogPackages.oxide-code;
        bin = "ox";
        wrapArgs = agentsLib.proxy.mkProxyWrapArgs config.agents.proxy;
      }
    else
      flakeCatalogPackages.oxide-code;
in
{
  options = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = config.agents.oxide-code.enable or false;
      defaultText = lib.literalExpression "config.agents.oxide-code.enable or false";
      description = "Register the Oxide Code ACP server";
    };

    executable = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = defaultExecutable;
      description = "Path to an existing ox executable for the ACP server";
    };
  };

  packages = lib.optional (adapterCfg.enable && needsOxPackage) package;

  agents = lib.optionalAttrs adapterCfg.enable {
    ox.argv = [
      (lib.defaultTo (profileBin "ox") adapterCfg.executable)
      "acp"
    ];
  };
}
