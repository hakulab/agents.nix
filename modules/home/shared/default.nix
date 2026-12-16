# ==================================================================================================
# Shared Home Manager Module (agents.*)
# ==================================================================================================

{
  self,
  devkit,
  flake-catalog,
  agentsLib,
  repoRoot,
}:

{
  config,
  pkgs,
  lib,
  ...
}:

let
  devkitLib = devkit.lib;
  assetsDir = lib.path.append repoRoot "assets";
  scriptsDir = lib.path.append repoRoot "scripts";
  fragmentsDir = lib.path.append assetsDir "prompt-fragments";

  renderer = agentsLib.prompts.mkPromptRenderer {
    "@comments@\n" = lib.path.append fragmentsDir "comments.md";
    "@completeness@\n" = lib.path.append fragmentsDir "completeness.md";
    "@phrasing@\n" = lib.path.append fragmentsDir "phrasing.md";
    "@proseTics@\n" = lib.path.append fragmentsDir "prose-tics.md";
    "@readOnly@\n" = lib.path.append fragmentsDir "read-only.md";
  };

  promptFragments = {
    inherit (renderer) renderPrompt readPrompt;
    phrasing = renderer.fragments."@phrasing@\n";
    roleSections = {
      preamble = builtins.readFile (lib.path.append fragmentsDir "preamble.md");
      memory = builtins.readFile (lib.path.append fragmentsDir "memory.md");
      coordination = builtins.readFile (lib.path.append fragmentsDir "coordination.md");
      status = builtins.readFile (lib.path.append fragmentsDir "status.md");
    };
  };

  selfPackages = self.packages.${pkgs.stdenv.hostPlatform.system};

  anyHarnessEnabled =
    (config.agents.claude-code.enable or false)
    || (config.agents.codex.enable or false)
    || (config.agents.omp.enable or false)
    || (config.agents.agy.enable or false)
    || (config.agents.oxide-code.enable or false);

  configDirs = {
    claude = "${config.home.homeDirectory}/.claude";

    codex =
      if config.home.preferXdgDirectories then
        "${config.xdg.configHome}/codex"
      else
        "${config.home.homeDirectory}/.codex";

    omp = "${config.home.homeDirectory}/.omp/agent";

    agy = "${config.home.homeDirectory}/.gemini/config";

    ox = "${config.xdg.configHome}/ox";
  };
in
{
  imports = [
    (import ./instructions.nix {
      inherit agentsLib assetsDir;
      devkitOutPath = devkit.outPath;
      inherit promptFragments;
    })
    (import ./roles {
      inherit assetsDir promptFragments;
    })
    (import ./permissions.nix {
      inherit agentsLib;
    })

    (import ./profiles {
      inherit
        agentsLib
        devkitLib
        scriptsDir
        ;
    })
    (import ./model-call.nix {
      inherit devkitLib scriptsDir;
    })

    (import ./mcp {
      inherit self flake-catalog agentsLib;
    })
    (import ./notify.nix {
      inherit devkitLib scriptsDir;
    })
    (import ./hooks {
      inherit
        self
        devkitLib
        agentsLib
        promptFragments
        scriptsDir
        ;
    })
    (import ./skills {
      inherit
        agentsLib
        assetsDir
        devkitLib
        promptFragments
        scriptsDir
        ;
    })
  ];

  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents = {
    proxy = agentsLib.proxy.mkProxyOptions "coding agents";

    resolved = {
      anyHarnessEnabled = lib.mkOption {
        type = lib.types.bool;
        internal = true;
        readOnly = true;
      };

      chromiumPackage = lib.mkOption {
        type = lib.types.nullOr lib.types.package;
        internal = true;
        readOnly = true;
      };

      configDirs = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        readOnly = true;
        description = "Resolved per-assistant configuration directory paths";
      };

      preferences = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        readOnly = true;
        description = "Resolved shared assistant preferences such as askTimeout and plansDir";
      };
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.resolved = {
    inherit anyHarnessEnabled configDirs;
    chromiumPackage = selfPackages.browser-tools.chromium;
    preferences = {
      askTimeout = 300;
      plansDir = ".agents/plans";
    };
  };
}
