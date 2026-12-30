# ==================================================================================================
# Home Manager Module Evaluation Checks
# ==================================================================================================

{
  self,
  pkgs,
  lib,
  devkit,
  nushell,
  home-manager,
  flake-catalog,
  agentsLib,
  darwinPkgs,
  repoRoot,
}:

let
  # ------------------------------------------------------------------------------------------------
  # Mock inputs
  # ------------------------------------------------------------------------------------------------
  mkStubFor = evalPkgs: name: evalPkgs.writeShellScriptBin name "exit 0";

  mkMockPackagesFor =
    evalPkgs:
    let
      stub = mkStubFor evalPkgs;

      codex =
        (evalPkgs.writeShellScriptBin "codex" ''
          if [ "''${1-}" = "debug" ] && [ "''${2-}" = "models" ]; then
            printf '%s\n' '{"models":[{"slug":"gpt-6.3-astra","supported_in_api":true,"default_reasoning_level":"medium"}]}'
          fi
        '')
        // {
          version = "0.0.0";
        };

      agy = evalPkgs.writeShellScriptBin "agy" ''
        printf '%s\n' \
          "''${HTTPS_PROXY-}" \
          "''${NO_PROXY-}" \
          "''${GEMINI_API_KEY-}" \
          "''${GOOGLE_GEMINI_BASE_URL-}" \
          "''${AGY_ADC_AUTH-}" \
          "$@"
      '';

      omp = evalPkgs.writeShellScriptBin "omp" ''
        set -euo pipefail
        printf '%s\n' "$@"
      '';

      ox = evalPkgs.writeShellScriptBin "ox" ''
        printf '%s\n' \
          "''${HTTPS_PROXY-}" \
          "''${NO_PROXY-}" \
          "$@"
      '';

      t3codeBase = stub "t3code";
      t3code = t3codeBase // {
        override = _: t3codeBase;
      };

      workmuxSrc = evalPkgs.runCommand "workmux-src" { } ''
        mkdir -p "$out/resources/omp/extensions"
        echo "export default function () {}" > "$out/resources/omp/extensions/workmux-status.ts"
      '';

      workmux = (stub "workmux") // {
        src = workmuxSrc;
      };
    in
    {
      llm-agents = {
        antigravity-cli = agy;
        ccusage = stub "ccusage";
        claude-agent-acp = stub "claude-agent-acp";
        claude-code = stub "claude";
        inherit codex;
        codex-acp = stub "codex-acp";
        inherit omp workmux;
      };

      flake-catalog = {
        activity-report = stub "activity-report";
        agent-memory = stub "agent-memory";
        agent-project-move = stub "agent-project-move";
        oxide-code = ox;
        statusline = stub "statusline";
      };

      nixpkgs-unstable = {
        ctx7 = stub "ctx7";
        inherit t3code;
      };

      self = self.packages.${evalPkgs.stdenv.hostPlatform.system} // {
        browser-tools = {
          chromium = stub "chromium";
        };
      };
    };

  pkgsBySystem = {
    aarch64-darwin = darwinPkgs;
  }
  // {
    ${pkgs.stdenv.hostPlatform.system} = pkgs;
  };

  mockPackagesBySystem = lib.mapAttrs (_: mkMockPackagesFor) pkgsBySystem;

  mockLlmAgents = {
    packages = lib.mapAttrs (_: p: p.llm-agents) mockPackagesBySystem;
  };

  mockFlakeCatalog = {
    inherit (flake-catalog) homeManagerModules;
    packages = lib.mapAttrs (_: p: p.flake-catalog) mockPackagesBySystem;
  };

  mockNixpkgsUnstable = {
    legacyPackages = lib.mapAttrs (_: p: p.nixpkgs-unstable) mockPackagesBySystem;
  };

  mockSelf = {
    inherit (self) outPath;
    packages = lib.mapAttrs (_: p: p.self) mockPackagesBySystem;
  };

  # ------------------------------------------------------------------------------------------------
  # Module and harness setup
  # ------------------------------------------------------------------------------------------------
  homeManagerModules = import ../../modules/home {
    self = mockSelf;
    nixpkgs-unstable = mockNixpkgsUnstable;
    inherit devkit;
    llm-agents = mockLlmAgents;
    flake-catalog = mockFlakeCatalog;
    inherit agentsLib repoRoot;
  };

  harness = import ./harness.nix {
    inherit
      pkgs
      lib
      nushell
      home-manager
      ;
    stubs = mockPackagesBySystem.${pkgs.stdenv.hostPlatform.system};
  };

  # ------------------------------------------------------------------------------------------------
  # Check suites
  # ------------------------------------------------------------------------------------------------
  sharedChecks = import ./shared.nix {
    inherit lib harness homeManagerModules;
  };

  claudeCodeChecks = import ./claude-code {
    inherit lib harness homeManagerModules;
  };

  codexChecks = import ./codex {
    inherit lib harness homeManagerModules;
  };

  agyChecks = import ./agy {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      ;
  };

  ompChecks = import ./omp {
    inherit lib harness homeManagerModules;
  };

  oxideCodeChecks = import ./oxide-code {
    inherit lib harness homeManagerModules;
  };

  toolChecks = import ./tools {
    inherit
      pkgs
      lib
      harness
      homeManagerModules
      darwinPkgs
      ;
  };
in
{
  home-default = import ./bundle.nix {
    inherit lib harness homeManagerModules;
  };

  inherit (sharedChecks) home-shared home-shared-artifacts;
  inherit (claudeCodeChecks) home-claude-code home-claude-code-artifacts;
  inherit (codexChecks) home-codex home-codex-artifacts;
  inherit (agyChecks) home-agy home-agy-artifacts;
  inherit (ompChecks) home-omp home-omp-artifacts;
  inherit (oxideCodeChecks) home-oxide-code home-oxide-code-artifacts;
  inherit (toolChecks) home-activity-report home-ccusage home-t3code;
}
