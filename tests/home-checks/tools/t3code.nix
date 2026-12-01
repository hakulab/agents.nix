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
  inherit (harness) check evalModulesWith;

  defaultCfg = evalModulesWith {
    modules = [
      homeManagerModules.t3code
      {
        agents.t3code.enable = true;
      }
    ];
  };

  providerCaCfg = evalModulesWith {
    modules = [
      homeManagerModules.t3code
      {
        agents = {
          providers.my-gw = {
            baseUrl = "https://gw.example.test";
            caCertFile = "/run/secrets/provider-ca.pem";
          };
          t3code.enable = true;
        };
      }
    ];
  };

  multiProviderCaCfg = evalModulesWith {
    modules = [
      homeManagerModules.t3code
      {
        agents = {
          providers = {
            gw-a = {
              baseUrl = "https://a.example.test";
              caCertFile = "/run/secrets/ca-a.pem";
            };
            gw-b = {
              baseUrl = "https://b.example.test";
              caCertFile = "/run/secrets/ca-b.pem";
            };
          };
          t3code.enable = true;
        };
      }
    ];
  };

  headlessLanCfg = evalModulesWith {
    modules = [
      homeManagerModules.t3code
      {
        agents.t3code = {
          enable = true;
          headless = true;
          lan = true;
          service.enable = true;
        };
      }
    ];
  };

  darwinCfg = evalModulesWith {
    evalPkgs = darwinPkgs;
    modules = [
      homeManagerModules.t3code
      {
        agents.t3code = {
          enable = true;
          lan = true;
          service.launchdLabel = "org.example.t3code";
        };
      }
    ];
  };
in
check "home-t3code" [
  {
    name = "t3code caCertFile infers unique provider cert and stays null on absence or ambiguity";
    ok =
      defaultCfg.agents.t3code.caCertFile == null
      && providerCaCfg.agents.t3code.caCertFile == "/run/secrets/provider-ca.pem"
      && multiProviderCaCfg.agents.t3code.caCertFile == null
      && lib.all (a: a.assertion) providerCaCfg.assertions
      && lib.all (a: a.assertion) multiProviderCaCfg.assertions;
  }
  {
    name = "t3code configures systemd on Linux, launchd on Darwin, and passes --lan when enabled";
    ok =
      (
        if pkgs.stdenv.isDarwin then
          defaultCfg.launchd.agents ? t3code-serve
          && lib.elem "--lan" headlessLanCfg.launchd.agents.t3code-serve.config.ProgramArguments
        else
          defaultCfg.systemd.user.services ? t3code-serve
          && lib.any (lib.hasInfix "--lan") (
            lib.toList headlessLanCfg.systemd.user.services.t3code-serve.Service.ExecStart
          )
      )
      && darwinCfg.launchd.agents.t3code-serve.config.Label == "org.example.t3code"
      && !(darwinCfg.systemd.user.services ? t3code-serve)
      && lib.elem "--lan" darwinCfg.launchd.agents.t3code-serve.config.ProgramArguments
      && lib.all (a: a.assertion) defaultCfg.assertions
      && lib.all (a: a.assertion) headlessLanCfg.assertions
      && lib.all (a: a.assertion) darwinCfg.assertions;
  }
]
