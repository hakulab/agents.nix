# ==================================================================================================
# CCUsage Home Manager Evaluation Checks
# ==================================================================================================

{
  harness,
  homeManagerModules,
}:

let
  inherit (harness) check mkEval;

  rates = {
    input = 3;
    output = 15;
    cacheRead = 0.3;
    cacheWrite = 3.75;
  };

  derivedCfg = mkEval {
    modules = [
      homeManagerModules.ccusage
      {
        agents = {
          models.catalog = {
            routed = {
              name = "Routed";
              channelId = {
                gateway = "gw/alias";
                inactive = "unused/alias";
              };
              channelCost.gateway = rates;
              channelBilledCost = {
                gateway.input = 0;
                inactive = rates;
              };
            };

            plain = {
              name = "Plain";
              channelBilledCost.gateway = rates;
            };
          };

          providers.my-gw = {
            baseUrl = "https://gw.example.test";
            channels.gateway.family = "claude";
          };

          ccusage = {
            enable = true;
            pricingOverrides."gw/alias".outputCostPerToken = 0.0001;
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
    name = "ccusage emits active channel pricing with overrides and omits empty config";
    ok =
      let
        routed = derivedCfg.agents.resolved.modelCatalog.models.routed;
        ccusageJson = derivedCfg.xdg.configFile."claude/ccusage.json".source.value;
        overrides = ccusageJson.claude.defaults.pricingOverrides;
      in
      routed.channelCost.gateway == rates
      && ccusageJson.antigravity.defaults.pricingOverrides == overrides
      &&
        builtins.attrNames overrides == [
          "alias"
          "gw/alias"
          "plain"
        ]
      && overrides.alias.inputCostPerToken == 0
      && overrides.alias.outputCostPerToken == 0.000015
      && overrides."gw/alias".inputCostPerToken == 0
      && overrides."gw/alias".outputCostPerToken == 0.0001
      && overrides.plain.inputCostPerToken == 0.000003
      && !(emptyCfg.xdg.configFile ? "claude/ccusage.json");
  }
]
