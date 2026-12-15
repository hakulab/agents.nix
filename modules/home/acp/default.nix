# ==================================================================================================
# Agent Client Protocol (ACP) Module (agents.acp)
# ==================================================================================================

{
  self,
  llm-agents,
  flake-catalog,
  agentsLib,
  sharedModule,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.agents.acp;
  system = pkgs.stdenv.hostPlatform.system;
  selfPackages = self.packages.${system};
  llmAgentsPackages = llm-agents.packages.${system};
  flakeCatalogPackages = flake-catalog.packages.${system};
  json = pkgs.formats.json { };

  # ------------------------------------------------------------------------------------------------
  # Shared adapter helpers
  # ------------------------------------------------------------------------------------------------
  # Session identity includes argv. Keep paths stable across rebuilds and upstream basenames intact
  # for adapter detection.
  profileBin = name: "${config.home.profileDirectory}/bin/${name}";

  programPackage = program: if program.enable or false then program.package or null else null;

  programExecutable =
    name: program:
    let
      package = programPackage program;
    in
    if package != null then lib.getExe' package name else null;

  # Adapters export their resolved binary to child agents. Override inherited values so nested
  # delegation also uses wrapped assistant launchers when configured.
  mkAdapter =
    {
      pkg,
      bin,
      executableVar,
      executable,
    }:
    if executable != null then
      agentsLib.wrapPackage {
        inherit pkgs pkg bin;
        envVars.${executableVar} = executable;
      }
    else
      pkg;

  # ------------------------------------------------------------------------------------------------
  # Package wrappers and adapters
  # ------------------------------------------------------------------------------------------------
  # acpx skips user settings by default, dropping Claude hooks, permissions, and instructions.
  acpxBin = agentsLib.wrapPackage {
    inherit pkgs;
    pkg = cfg.package;
    bin = "acpx";
    envVars.ACPX_CLAUDE_INCLUDE_USER_SETTINGS = "1";
  };

  claude = import ./claude.nix {
    inherit
      config
      lib
      llmAgentsPackages
      profileBin
      programExecutable
      mkAdapter
      ;
  };

  codex = import ./codex.nix {
    inherit
      config
      lib
      llmAgentsPackages
      profileBin
      programExecutable
      mkAdapter
      ;
  };

  agy = import ./agy.nix {
    inherit
      config
      pkgs
      lib
      agentsLib
      llmAgentsPackages
      profileBin
      programPackage
      ;
  };

  oxideCode = import ./oxide-code.nix {
    inherit
      config
      lib
      flakeCatalogPackages
      profileBin
      ;
  };

  adapters = [
    claude
    codex
    agy
    oxideCode
  ];

  # ------------------------------------------------------------------------------------------------
  # Client configuration
  # ------------------------------------------------------------------------------------------------
  agents = lib.foldl' (acc: adapter: acc // adapter.agents) { } adapters;

  configFile = json.generate "acpx-config.json" {
    inherit agents;
    inherit (cfg) defaultAgent timeout;
  };
in
{
  imports = [ sharedModule ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.acp = {
    enable = lib.mkEnableOption "Agent Client Protocol (acpx and agent adapters)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.acpx or selfPackages.acpx;
      defaultText = lib.literalExpression "pkgs.acpx or self.packages.\${system}.acpx";
      description = "Package providing the acpx CLI";
    };

    claudeAdapter = claude.options;

    codexAdapter = codex.options;

    agyAdapter = agy.options;

    oxideCodeAdapter = oxideCode.options;

    defaultAgent = lib.mkOption {
      type = lib.types.str;
      default = "codex";
      description = "Default ACP agent name written to ~/.acpx/config.json";
    };

    timeout = lib.mkOption {
      type = lib.types.ints.positive;
      default = 600;
      description = "Seconds each prompt waits for a response before acpx exits with code 3";
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config = lib.mkIf cfg.enable {
    home.packages = [ acpxBin ] ++ lib.concatMap (adapter: adapter.packages) adapters;

    home.file.".acpx/config.json".source = configFile;
  };
}
