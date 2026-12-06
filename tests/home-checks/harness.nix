# ==================================================================================================
# Home Manager Test Harness
# ==================================================================================================

{
  pkgs,
  lib,
  nushell,
  home-manager,
  homeManagerModules,
}:

let
  baseHarness = import ../lib.nix { inherit pkgs lib; };

  homeDirectory = if pkgs.stdenv.hostPlatform.isDarwin then "/Users/tester" else "/home/tester";

  mkStub = name: pkgs.writeShellScriptBin name "exit 0";

  sampleSkill = pkgs.runCommand "sample-skill" { } ''
    mkdir -p "$out/scripts"
    echo "# Sample" > "$out/SKILL.md"
    echo "echo ok" > "$out/scripts/check.sh"
  '';

  hasPackageNamed = name: cfg: lib.any (pkg: lib.getName pkg == name) cfg.home.packages;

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

  evalModulesWith =
    {
      evalPkgs ? pkgs,
      evalHomeDirectory ?
        if evalPkgs.stdenv.hostPlatform.isDarwin then "/Users/tester" else "/home/tester",
      modules,
    }:
    (home-manager.lib.homeManagerConfiguration {
      pkgs = evalPkgs;
      modules = [
        {
          home = {
            username = "tester";
            homeDirectory = evalHomeDirectory;
            stateVersion = "26.11";
          };
        }
      ]
      ++ modules;
    }).config;

  evalModules = modules: evalModulesWith { inherit modules; };

  evalHomeWith = modules: extraModule: evalModules (modules ++ [ extraModule ]);

  evalHome = evalHomeWith [ homeManagerModules.shared ];
in
baseHarness
// {
  inherit
    homeDirectory
    mkStub
    sampleSkill
    hasPackageNamed
    mkArtifactCheck
    evalModulesWith
    evalModules
    evalHomeWith
    evalHome
    ;
}
