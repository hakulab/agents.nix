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

  lanCfg = evalModulesWith {
    modules = [
      homeManagerModules.t3code
      {
        agents.t3code = {
          enable = true;
          lan = true;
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
    name = "t3code evaluates cleanly with unique, absent, and multiple provider caCertFile values";
    ok =
      lib.all (a: a.assertion) defaultCfg.assertions
      && lib.all (a: a.assertion) providerCaCfg.assertions
      && lib.all (a: a.assertion) multiProviderCaCfg.assertions;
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
      && lib.elem "--lan" darwinCfg.launchd.agents.t3code-serve.config.ProgramArguments
      && lib.all (a: a.assertion) defaultCfg.assertions
      && lib.all (a: a.assertion) lanCfg.assertions
      && lib.all (a: a.assertion) headlessLanCfg.assertions
      && lib.all (a: a.assertion) darwinCfg.assertions;
  }
]
