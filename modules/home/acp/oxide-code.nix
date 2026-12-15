# ==================================================================================================
# Oxide Code ACP Adapter (agents.acp.oxideCodeAdapter)
# ==================================================================================================

{
  config,
  lib,
  flakeCatalogPackages,
  profileBin,
}:

let
  adapterCfg = config.agents.acp.oxideCodeAdapter;

  defaultExecutable = if config.agents.oxide-code.enable or false then profileBin "ox" else null;

  needsOxPackage = adapterCfg.executable == null && defaultExecutable == null;
in
{
  options = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = config.agents.oxide-code.enable or false;
      defaultText = lib.literalExpression "config.agents.oxide-code.enable or false";
      description = "Register the Oxide Code ACP server";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = flakeCatalogPackages.oxide-code;
      description = "Fallback package providing the ox binary";
    };

    executable = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = defaultExecutable;
      description = "Path to an existing ox executable for the ACP server";
    };
  };

  packages = lib.optional (adapterCfg.enable && needsOxPackage) adapterCfg.package;

  agents = lib.optionalAttrs adapterCfg.enable {
    ox.argv = [
      (lib.defaultTo (profileBin "ox") adapterCfg.executable)
      "acp"
    ];
  };
}
