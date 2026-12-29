# ==================================================================================================
# Antigravity CLI ACP Adapter (agents.acp.agyAdapter)
# ==================================================================================================

{
  config,
  pkgs,
  lib,
  agentsLib,
  llmAgentsPackages,
  profileBin,
  programPackage,
}:

let
  adapterCfg = config.agents.acp.agyAdapter;

  defaultExecutable =
    let
      package = programPackage (config.programs.antigravity-cli or { });
    in
    if package != null && lib.getName package != "gemini-cli" then profileBin "agy" else null;

  needsAgyPackage = adapterCfg.executable == null && defaultExecutable == null;

  agyDefaultSlug =
    let
      inherit
        (config.agents.resolved.resolveProfiles {
          profiles = { };
          nativeFamily = "gemini";
        })
        official
        ;
    in
    agentsLib.models.geminiSlugFor official.roles.default;

  package = agentsLib.wrapPackage {
    inherit pkgs;
    pkg = llmAgentsPackages.antigravity-cli;
    bin = "agy";
    wrapArgs = [
      "--add-flags"
      (lib.escapeShellArgs [
        "--model"
        agyDefaultSlug
      ])
    ]
    ++ agentsLib.proxy.mkProxyWrapArgs config.agents.proxy;
  };
in
{
  options = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = config.agents.agy.enable or false;
      defaultText = lib.literalExpression "config.agents.agy.enable or false";
      description = "Register the Antigravity CLI ACP server";
    };

    executable = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = defaultExecutable;
      description = "Path to an existing agy executable for the ACP server";
    };

    sandbox = lib.mkOption {
      type = lib.types.bool;
      default = !pkgs.stdenv.hostPlatform.isDarwin;
      defaultText = lib.literalExpression "!pkgs.stdenv.hostPlatform.isDarwin";
      description = ''
        Pass --sandbox to the agy ACP server. Disabled by default on Darwin because antigravity-cli
        Seatbelt profiles deny executing /nix/store and /etc/profiles binaries on macOS.
      '';
    };
  };

  packages = lib.optional (adapterCfg.enable && needsAgyPackage) package;

  agents = lib.optionalAttrs adapterCfg.enable {
    agy.argv = [
      (lib.defaultTo (profileBin "agy") adapterCfg.executable)
      "acp"
    ]
    ++ lib.optional adapterCfg.sandbox "--sandbox";
  };
}
