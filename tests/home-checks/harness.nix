# ==================================================================================================
# Home Manager Test Harness
# ==================================================================================================

{
  pkgs,
  lib,
  nushell,
  home-manager,
  stubs,
}:

let
  baseHarness = import ../lib.nix { inherit pkgs lib; };

  homeDirectoryFor =
    evalPkgs: if evalPkgs.stdenv.hostPlatform.isDarwin then "/Users/tester" else "/home/tester";

  homeDirectory = homeDirectoryFor pkgs;

  mkStub = name: pkgs.writeShellScriptBin name "exit 0";

  sampleSkill = pkgs.runCommand "sample-skill" { } ''
    mkdir -p "$out/scripts"
    echo "# Sample" > "$out/SKILL.md"
    echo "echo ok" > "$out/scripts/check.sh"
  '';

  findPackage =
    name: cfg:
    lib.findFirst (
      pkg: lib.getName pkg == name || (pkg.meta.mainProgram or null) == name
    ) null cfg.home.packages;

  mkArtifactCheck =
    {
      name,
      script,
      artifacts,
      env ? { },
      buildInputs ? [ ],
    }:
    pkgs.runCommand "check-home-${name}-artifacts"
      (
        {
          nativeBuildInputs = [ nushell ];
          inherit buildInputs;
          ARTIFACTS = builtins.toJSON artifacts;
        }
        // env
      )
      ''
        nu --no-config-file ${script}
        touch "$out"
      '';

  baseHomeModule = evalPkgs: {
    home = {
      username = "tester";
      homeDirectory = homeDirectoryFor evalPkgs;
      stateVersion = "26.11";
    };
  };

  mkEval =
    {
      evalPkgs ? pkgs,
      modules ? [ ],
      baseConfig ? { },
    }:
    (home-manager.lib.homeManagerConfiguration {
      pkgs = evalPkgs;
      modules = [
        (baseHomeModule evalPkgs)
        baseConfig
      ]
      ++ modules;
    }).config;

  mkFailedAssertions =
    {
      modules ? [ ],
      baseConfig ? { },
    }:
    let
      extendedLib = import "${home-manager}/modules/lib/stdlib-extended.nix" pkgs.lib;
      hmModules = import "${home-manager}/modules/modules.nix" {
        inherit pkgs;
        lib = extendedLib;
        check = true;
        useNixpkgsModule = false;
      };
      evaluated = extendedLib.evalModules {
        modules = [
          (baseHomeModule pkgs)
          baseConfig
        ]
        ++ modules
        ++ hmModules;
        class = "homeManager";
        specialArgs = {
          modulesPath = "${home-manager}/modules";
        };
      };
    in
    map (a: a.message) (builtins.filter (a: !a.assertion) evaluated.config.assertions);

  assertionChecks =
    {
      modules ? [ ],
      baseConfig ? { },
    }:
    map (
      case:
      let
        failed = mkFailedAssertions {
          modules = modules ++ [ case.config ];
          inherit baseConfig;
        };
      in
      {
        inherit (case) name;
        ok = lib.any (lib.hasInfix case.expected) failed;
        detail =
          if failed == [ ] then
            "no assertions failed (expected substring: ${case.expected})"
          else
            "failed assertions: ${lib.concatStringsSep "; " failed}";
      }
    );

  conflictingCaProviders = {
    gw-a = {
      baseUrl = "https://gw-a.example.test";
      caCertFile = "/run/secrets/ca-a.pem";
    };
    gw-b = {
      baseUrl = "https://gw-b.example.test";
      caCertFile = "/run/secrets/ca-b.pem";
    };
  };

  fixtures = baseHarness.fixtures // {
    mkHttpMcp = displayName: url: {
      type = "http";
      inherit displayName url;
    };

    inherit conflictingCaProviders;

    conflictingCaAgents = family: {
      providers = conflictingCaProviders;
      profiles = {
        prof-a = {
          provider = "gw-a";
          inherit family;
        };
        prof-b = {
          provider = "gw-b";
          inherit family;
        };
      };
    };

    gatewayAgents = {
      models.catalog = {
        claude-opus-5-5.channelId.anthropic = "gw/primary";
        gemini-4-neon.channelId.google = "alt/writer";
      };

      providers.my-gateway = {
        baseUrl = "https://gw.example.test";
        apiUrls = {
          anthropic-messages = "https://gw.example.test/anthropic";
          openai-responses = "https://gw.example.test/openai";
        };
        apiKeyFile = "/run/secrets/gw-default";
        channels = {
          anthropic.family = "claude";
          google.family = "gemini";
        };
      };

      profiles.work-claude = {
        provider = "my-gateway";
        family = "claude";
        channel = "anthropic";
      };
    };

    missingBaseUrlAgents = {
      providers.no-url = { };
      profiles.gw-gpt = {
        provider = "no-url";
        family = "gpt";
      };
    };
  };
in
baseHarness
// {
  inherit
    homeDirectory
    mkStub
    stubs
    sampleSkill
    findPackage
    mkArtifactCheck
    mkEval
    assertionChecks
    fixtures
    ;
}
