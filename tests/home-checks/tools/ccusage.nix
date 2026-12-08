# ==================================================================================================
# CCUsage Home Manager Evaluation Checks
# ==================================================================================================

{
  lib,
  harness,
  homeManagerModules,
}:

let
  inherit (harness) check evalModulesWith;

  derivedCfg = evalModulesWith {
    modules = [
      homeManagerModules.ccusage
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

  bareActiveCfg = evalModulesWith {
    modules = [
      homeManagerModules.ccusage
      {
        agents = {
          models.catalog = {
            claude-sonnet-5-5.channelBilledCost.gateway = {
              input = 3;
              output = 15;
              cacheRead = 0.3;
              cacheWrite = 3.75;
            };
            claude-haiku-5-5.channelBilledCost.inactive = {
              input = 1;
              output = 5;
              cacheRead = 0.1;
              cacheWrite = 1.25;
            };
          };

          providers.my-gw = {
            baseUrl = "https://gw.example.test";
            channels.gateway.family = "claude";
          };

          ccusage.enable = true;
        };
      }
    ];
  };

  bareInactiveCfg = evalModulesWith {
    modules = [
      homeManagerModules.ccusage
      {
        agents = {
          models.catalog.claude-sonnet-5-5.channelBilledCost.inactive = {
            input = 3;
            output = 15;
            cacheRead = 0.3;
            cacheWrite = 3.75;
          };

          ccusage.enable = true;
        };
      }
    ];
  };

  emptyCfg = evalModulesWith {
    modules = [
      homeManagerModules.ccusage
      {
        agents.ccusage.enable = true;
      }
    ];
  };
in
check "home-ccusage" [
  {
    name = "ccusage derives channelBilledCost for active channels, merges overrides, and omits empty config";
    ok =
      let
        ccusageJson = derivedCfg.xdg.configFile."claude/ccusage.json".source.value;
        overrides = ccusageJson.claude.defaults.pricingOverrides;
      in
      ccusageJson.antigravity.defaults.pricingOverrides == overrides
      && overrides ? "gw/claude-opus-5-5"
      && overrides ? claude-opus-5-5
      && !(overrides ? "unused/claude-opus-5-5")
      && overrides."gw/claude-opus-5-5".inputCostPerToken == 0.00001
      && overrides."gw/claude-opus-5-5".outputCostPerToken == 0.0001
      && overrides.claude-opus-5-5.outputCostPerToken == 0.00005
      && !(emptyCfg.xdg.configFile ? "claude/ccusage.json")
      && lib.all (a: a.assertion) derivedCfg.assertions;
  }
  {
    name = "ccusage derives bare-alias channelBilledCost without channelId only for active channels";
    ok =
      let
        ccusageJson = bareActiveCfg.xdg.configFile."claude/ccusage.json".source.value;
        overrides = ccusageJson.claude.defaults.pricingOverrides;
      in
      ccusageJson.antigravity.defaults.pricingOverrides == overrides
      && overrides ? claude-sonnet-5-5
      && !(overrides ? claude-haiku-5-5)
      && overrides.claude-sonnet-5-5.inputCostPerToken == 0.000003
      && overrides.claude-sonnet-5-5.outputCostPerToken == 0.000015
      && overrides.claude-sonnet-5-5.cacheReadInputTokenCost == 0.0000003
      && overrides.claude-sonnet-5-5.cacheCreationInputTokenCost == 0.00000375
      && !(bareInactiveCfg.xdg.configFile ? "claude/ccusage.json")
      && lib.all (a: a.assertion) bareActiveCfg.assertions
      && lib.all (a: a.assertion) bareInactiveCfg.assertions;
  }
]
