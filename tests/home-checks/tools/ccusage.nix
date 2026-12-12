# ==================================================================================================
# CCUsage Home Manager Evaluation Checks
# ==================================================================================================

{
  harness,
  homeManagerModules,
}:

let
  inherit (harness) check mkEval;

  derivedCfg = mkEval {
    modules = [
      homeManagerModules.ccusage
      {
        agents = {
          models.catalog = {
            claude-opus-5-5 = {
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

            "gpt-6.3-astra" = {
              channelCost.openai.output = 50;
              channelBilledCost.openai.input = 0;
            };
          };

          providers.my-gw = {
            baseUrl = "https://gw.example.test";
            channels = {
              gateway.family = "claude";
              openai.family = "gpt";
            };
          };

          ccusage = {
            enable = true;
            pricingOverrides."gw/claude-opus-5-5".outputCostPerToken = 0.0001;
          };
        };
      }
    ];
  };

  emptyCfg = mkEval {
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
        astra = derivedCfg.agents.resolved.modelCatalog.models."gpt-6.3-astra";
      in
      ccusageJson.antigravity.defaults.pricingOverrides == overrides
      && overrides ? "gw/claude-opus-5-5"
      && overrides ? claude-opus-5-5
      && !(overrides ? "unused/claude-opus-5-5")
      && overrides."gw/claude-opus-5-5".inputCostPerToken == 0.00001
      && overrides."gw/claude-opus-5-5".outputCostPerToken == 0.0001
      && overrides.claude-opus-5-5.outputCostPerToken == 0.00005
      && overrides ? claude-sonnet-5-5
      && overrides.claude-sonnet-5-5.inputCostPerToken == 0.000003
      && !(overrides ? claude-haiku-5-5)
      && astra.channelCost.openai.input == 8
      &&
        overrides."gpt-6.3-astra" == {
          inputCostPerToken = 0;
          outputCostPerToken = 0.00005;
          cacheReadInputTokenCost = 0.4 / 1000000.0;
          cacheCreationInputTokenCost = 0.00001;
        }
      && !(emptyCfg.xdg.configFile ? "claude/ccusage.json");
  }
]
