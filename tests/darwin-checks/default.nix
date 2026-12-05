# ==================================================================================================
# Darwin Module Evaluation Checks
# ==================================================================================================

{
  pkgs,
  lib,
  darwinModules,
}:

let
  harness = import ../lib.nix { inherit pkgs lib; };
  inherit (harness) check;

  darwinStub = {
    options = {
      assertions = lib.mkOption {
        type = lib.types.listOf (lib.types.attrsOf lib.types.unspecified);
        default = [ ];
      };

      homebrew = {
        enable = lib.mkEnableOption "Homebrew";

        casks = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
      };
    };
  };

  evalDarwinWith =
    modules: extraModule:
    (lib.evalModules {
      class = "darwin";
      modules = [ darwinStub ] ++ modules ++ [ extraModule ];
    }).config;

  evalDarwin = evalDarwinWith [ darwinModules.default ];

  defaultCfg = evalDarwin { };

  deduplicatedCfg = evalDarwinWith [
    darwinModules.default
    darwinModules.default
  ] { };

  allEnabledCfg = evalDarwin {
    homebrew.enable = true;
    agents = {
      computerUse.enable = true;
      desktopApps = {
        antigravity.enable = true;
        chatgpt.enable = true;
        grokBuild.enable = true;
      };
    };
  };

  noHomebrewCfg = evalDarwin {
    homebrew.enable = false;
    agents.computerUse.enable = true;
  };
in
{
  darwin-modules = check "darwin-modules" [
    {
      name = "darwinModules.default is a no-op when nothing is enabled";
      ok = defaultCfg.homebrew.casks == [ ] && lib.all (a: a.assertion) defaultCfg.assertions;
    }
    {
      name = "importing darwinModules.default twice deduplicates cleanly";
      ok = deduplicatedCfg.homebrew.casks == [ ] && lib.all (a: a.assertion) deduplicatedCfg.assertions;
    }
    {
      name = "enabling darwin module flags installs the expected Homebrew casks";
      ok =
        allEnabledCfg.homebrew.casks == [
          "cuadriver"
          "antigravity"
          "chatgpt"
          "grok-build-app"
        ]
        && lib.all (a: a.assertion) allEnabledCfg.assertions;
    }
    {
      name = "enabling a darwin module flag fails assertion when homebrew.enable is false";
      ok = lib.any (
        a: !a.assertion && a.message == "agents.nix Darwin modules require homebrew.enable = true"
      ) noHomebrewCfg.assertions;
    }
  ];
}
