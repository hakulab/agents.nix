# ==================================================================================================
# Peripheral Tool Home Manager Evaluation Checks
# ==================================================================================================

{
  pkgs,
  lib,
  harness,
  homeModules,
  darwinPkgs,
}:

let
  inherit (harness) check evalModulesWith;

  # ------------------------------------------------------------------------------------------------
  # CCUsage: channelBilledCost derivation and user override merge
  # ------------------------------------------------------------------------------------------------
  derivedCcusageCfg = evalModulesWith {
    modules = [
      homeModules.ccusage
      {
        agents = {
          models.catalog.claude-opus-5-5 = {
            channelId = {
              gateway = "gw/claude-opus-5-5";
              inactive = "unused/claude-opus-5-5";
            };
            channelBilledCost = {
              gateway = {
                input = 10;
                output = 50;
                cacheRead = 1;
                cacheWrite = 12;
              };
              inactive = {
                input = 99;
                output = 99;
                cacheRead = 99;
                cacheWrite = 99;
              };
            };
          };

          providers.my-gw = {
            baseUrl = "https://gw.example.test";
            channels.gateway.family = "claude";
          };

          ccusage = {
            enable = true;
            pricingOverrides."gw/claude-opus-5-5".outputCostPerToken = 0.0001;
          };
        };
      }
    ];
  };

  emptyCcusageCfg = evalModulesWith {
    modules = [
      homeModules.ccusage
      {
        agents.ccusage.enable = true;
      }
    ];
  };

  derivedCcusageJson =
    builtins.fromJSON
      derivedCcusageCfg.xdg.configFile."claude/ccusage.json".source.value;

  # ------------------------------------------------------------------------------------------------
  # Activity Report: Workmux prefix regex escaping
  # ------------------------------------------------------------------------------------------------
  activityWorkmuxCfg = evalModulesWith {
    modules = [
      homeModules.activity-report
      homeModules.workmux
      {
        agents = {
          activity-report = {
            enable = true;
            excludedDirs = [ "/tmp/scratch" ];
          };
          workmux = {
            enable = true;
            settings.worktree_prefix = "wm.v1-";
          };
        };
      }
    ];
  };

  activityStandaloneCfg = evalModulesWith {
    modules = [
      homeModules.activity-report
      {
        agents.activity-report.enable = true;
      }
    ];
  };

  # ------------------------------------------------------------------------------------------------
  # T3 Code: CA cert inference and Darwin / Linux service smoke
  # ------------------------------------------------------------------------------------------------
  t3codeDefaultCfg = evalModulesWith {
    modules = [
      homeModules.t3code
      {
        agents.t3code.enable = true;
      }
    ];
  };

  t3codeProviderCaCfg = evalModulesWith {
    modules = [
      homeModules.t3code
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

  t3codeMultiProviderCaCfg = evalModulesWith {
    modules = [
      homeModules.t3code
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

  t3codeHeadlessLanCfg = evalModulesWith {
    modules = [
      homeModules.t3code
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

  t3codeDarwinCfg = evalModulesWith {
    evalPkgs = darwinPkgs;
    modules = [
      homeModules.t3code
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
check "home-peripheral-tools" [
  {
    name = "ccusage derives channelBilledCost for active channels, merges overrides, and omits empty config";
    ok =
      derivedCcusageJson.claude.defaults.pricingOverrides ? "gw/claude-opus-5-5"
      && derivedCcusageJson.claude.defaults.pricingOverrides ? "claude-opus-5-5"
      && !(derivedCcusageJson.claude.defaults.pricingOverrides ? "unused/claude-opus-5-5")
      &&
        derivedCcusageJson.claude.defaults.pricingOverrides."gw/claude-opus-5-5".inputCostPerToken
        == 0.00001
      &&
        derivedCcusageJson.claude.defaults.pricingOverrides."gw/claude-opus-5-5".outputCostPerToken
        == 0.0001
      &&
        derivedCcusageJson.claude.defaults.pricingOverrides."claude-opus-5-5".outputCostPerToken == 0.00005
      && !(emptyCcusageCfg.xdg.configFile ? "claude/ccusage.json")
      && lib.all (a: a.assertion) derivedCcusageCfg.assertions;
  }
  {
    name = "activity-report escapes custom Workmux worktree_prefix and omits regex when workmux is disabled";
    ok =
      activityWorkmuxCfg.programs.activity-report.settings.excluded_dirs == [
        "/[^/]+__worktrees/wm\\.v1-"
        "/tmp/scratch"
      ]
      && !(activityStandaloneCfg.programs.activity-report.settings ? excluded_dirs)
      && lib.all (a: a.assertion) activityWorkmuxCfg.assertions;
  }
  {
    name = "t3code caCertFile infers unique provider cert and stays null on absence or ambiguity";
    ok =
      t3codeDefaultCfg.agents.t3code.caCertFile == null
      && t3codeProviderCaCfg.agents.t3code.caCertFile == "/run/secrets/provider-ca.pem"
      && t3codeMultiProviderCaCfg.agents.t3code.caCertFile == null
      && lib.all (a: a.assertion) t3codeProviderCaCfg.assertions
      && lib.all (a: a.assertion) t3codeMultiProviderCaCfg.assertions;
  }
  {
    name = "t3code configures systemd on Linux, launchd on Darwin, and passes --lan when enabled";
    ok =
      (
        if pkgs.stdenv.isDarwin then
          t3codeDefaultCfg.launchd.agents ? t3code-serve
          && lib.elem "--lan" t3codeHeadlessLanCfg.launchd.agents.t3code-serve.config.ProgramArguments
        else
          t3codeDefaultCfg.systemd.user.services ? t3code-serve
          && lib.any (lib.hasInfix "--lan") (
            lib.toList t3codeHeadlessLanCfg.systemd.user.services.t3code-serve.Service.ExecStart
          )
      )
      && t3codeDarwinCfg.launchd.agents.t3code-serve.config.Label == "org.example.t3code"
      && !(t3codeDarwinCfg.systemd.user.services ? t3code-serve)
      && lib.elem "--lan" t3codeDarwinCfg.launchd.agents.t3code-serve.config.ProgramArguments
      && lib.all (a: a.assertion) t3codeDefaultCfg.assertions
      && lib.all (a: a.assertion) t3codeHeadlessLanCfg.assertions
      && lib.all (a: a.assertion) t3codeDarwinCfg.assertions;
  }
]
