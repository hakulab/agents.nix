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

        taps = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };

        brews = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };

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

  hasFailedAssertion =
    expectedMessage: cfg: lib.any (a: !a.assertion && a.message == expectedMessage) cfg.assertions;

  defaultCfg = evalDarwin { };

  deduplicatedCfg = evalDarwinWith [
    darwinModules.default
    darwinModules.agy
    darwinModules.computer-use
    darwinModules.desktop-apps
  ] { };

  agyCfg = evalDarwin {
    homebrew.enable = true;
    agents.agy.desktop.enable = true;
  };

  computerUseCfg = evalDarwin {
    homebrew.enable = true;
    agents.computerUse.enable = true;
  };

  computerUseCuaOnlyCfg = evalDarwin {
    homebrew.enable = true;
    agents.computerUse = {
      enable = true;
      peekaboo.enable = false;
    };
  };

  computerUsePeekabooOnlyCfg = evalDarwin {
    homebrew.enable = true;
    agents.computerUse = {
      enable = false;
      peekaboo.enable = true;
    };
  };

  desktopAppsCfg = evalDarwin {
    homebrew.enable = true;
    agents.desktopApps = {
      chatgpt.enable = true;
      cursor.enable = true;
      grok.enable = true;
    };
  };

  agyNoHomebrewCfg = evalDarwin {
    homebrew.enable = false;
    agents.agy.desktop.enable = true;
  };

  computerUseNoHomebrewCfg = evalDarwin {
    homebrew.enable = false;
    agents.computerUse.enable = true;
  };

  desktopAppsNoHomebrewCfg = evalDarwin {
    homebrew.enable = false;
    agents.desktopApps.cursor.enable = true;
  };
in
{
  darwin-modules = check "darwin-modules" [
    {
      name = "darwinModules.default is a no-op when nothing is enabled";
      ok =
        defaultCfg.homebrew.casks == [ ]
        && defaultCfg.homebrew.brews == [ ]
        && lib.all (a: a.assertion) defaultCfg.assertions;
    }
    {
      name = "importing darwinModules.default alongside individual modules deduplicates cleanly";
      ok =
        deduplicatedCfg.homebrew.casks == [ ]
        && deduplicatedCfg.homebrew.brews == [ ]
        && lib.all (a: a.assertion) deduplicatedCfg.assertions;
    }
    {
      name = "agents.agy.desktop installs the antigravity cask";
      ok =
        agyCfg.homebrew.casks == [ "antigravity" ]
        && agyCfg.homebrew.brews == [ ]
        && lib.all (a: a.assertion) agyCfg.assertions;
    }
    {
      name = "agents.computerUse installs cuadriver cask and peekaboo formula by default";
      ok =
        computerUseCfg.homebrew.casks == [ "cuadriver" ]
        && computerUseCfg.homebrew.brews == [ "peekaboo" ]
        && lib.all (a: a.assertion) computerUseCfg.assertions;
    }
    {
      name = "agents.computerUse allows disabling peekaboo independently";
      ok =
        computerUseCuaOnlyCfg.homebrew.casks == [ "cuadriver" ]
        && computerUseCuaOnlyCfg.homebrew.brews == [ ]
        && lib.all (a: a.assertion) computerUseCuaOnlyCfg.assertions;
    }
    {
      name = "agents.computerUse allows enabling peekaboo independently";
      ok =
        computerUsePeekabooOnlyCfg.homebrew.casks == [ ]
        && computerUsePeekabooOnlyCfg.homebrew.brews == [ "peekaboo" ]
        && lib.all (a: a.assertion) computerUsePeekabooOnlyCfg.assertions;
    }
    {
      name = "agents.desktopApps installs chatgpt, cursor, and grok-build-app casks";
      ok =
        desktopAppsCfg.homebrew.casks == [
          "chatgpt"
          "cursor"
          "grok-build-app"
        ]
        && desktopAppsCfg.homebrew.brews == [ ]
        && lib.all (a: a.assertion) desktopAppsCfg.assertions;
    }
    {
      name = "enabled darwin modules fail assertion when homebrew.enable is false";
      ok =
        hasFailedAssertion "agents.agy.desktop requires homebrew.enable = true" agyNoHomebrewCfg
        && hasFailedAssertion "agents.computerUse requires homebrew.enable = true" computerUseNoHomebrewCfg
        && hasFailedAssertion "agents.desktopApps requires homebrew.enable = true" desktopAppsNoHomebrewCfg;
    }
  ];
}
