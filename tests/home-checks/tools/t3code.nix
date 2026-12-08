# ==================================================================================================
# T3 Code Home Manager Evaluation Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeManagerModules,
  darwinPkgs,
}:

let
  inherit (harness)
    check
    findPackage
    mkEval
    mkStub
    ;

  stubT3code = mkStub "t3code";

  evalT3code =
    {
      evalPkgs ? pkgs,
      config ? { },
    }:
    mkEval {
      inherit evalPkgs;
      modules = [
        homeManagerModules.t3code
        config
      ];
      baseConfig.agents.t3code = {
        enable = true;
        package = stubT3code;
      };
    };

  defaultCfg = evalT3code { };

  providerCaCfg = evalT3code {
    config.agents.providers.my-gw = {
      baseUrl = "https://gw.example.test";
      caCertFile = "/run/secrets/provider-ca.pem";
    };
  };

  multiProviderCaCfg = evalT3code {
    config.agents.providers = harness.fixtures.conflictingCaProviders;
  };

  lanCfg = evalT3code {
    config.agents.t3code.lan = true;
  };

  headlessLanCfg = evalT3code {
    config.agents.t3code = {
      headless = true;
      lan = true;
    };
  };

  darwinCfg = evalT3code {
    evalPkgs = darwinPkgs;
    config.agents.t3code = {
      lan = true;
      service.launchdLabel = "org.example.t3code";
    };
  };

  desktopPostBuild = cfg: (findPackage "t3code-desktop" cfg).postBuild;
in
check "home-t3code" [
  {
    name = "t3code sets NODE_EXTRA_CA_CERTS only when providers define one unique caCertFile";
    ok =
      let
        defaultPostBuild = desktopPostBuild defaultCfg;
        singleCaPostBuild = desktopPostBuild providerCaCfg;
        multiCaPostBuild = desktopPostBuild multiProviderCaCfg;
      in
      !(lib.hasInfix "NODE_EXTRA_CA_CERTS" defaultPostBuild)
      && lib.hasInfix "NODE_EXTRA_CA_CERTS" singleCaPostBuild
      && lib.hasInfix "/run/secrets/provider-ca.pem" singleCaPostBuild
      && !(lib.hasInfix "NODE_EXTRA_CA_CERTS" multiCaPostBuild);
  }
  {
    name = "t3code configures systemd/launchd, passes --lan, and disables service when headless";
    ok =
      (
        if pkgs.stdenv.hostPlatform.isDarwin then
          defaultCfg.launchd.agents ? t3code-serve
          && lib.elem "--lan" lanCfg.launchd.agents.t3code-serve.config.ProgramArguments
          && !(headlessLanCfg.launchd.agents ? t3code-serve)
        else
          defaultCfg.systemd.user.services ? t3code-serve
          && lib.any (lib.hasInfix "--lan") (
            lib.toList lanCfg.systemd.user.services.t3code-serve.Service.ExecStart
          )
          && !(headlessLanCfg.systemd.user.services ? t3code-serve)
      )
      && darwinCfg.launchd.agents.t3code-serve.config.Label == "org.example.t3code"
      && !(darwinCfg.systemd.user.services ? t3code-serve)
      && lib.elem "--lan" darwinCfg.launchd.agents.t3code-serve.config.ProgramArguments;
  }
]
