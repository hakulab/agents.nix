# ==================================================================================================
# Home Manager Modules
# ==================================================================================================

{
  self,
  nixpkgs-unstable,
  devkit,
  llm-agents,
  flake-catalog,
  agentsLib,
  repoRoot,
}:

let
  mkHomeModule = name: module: {
    _class = "homeManager";
    _file = "${self}/flake.nix#homeManagerModules.${name}";
    key = "${self}/flake.nix#homeManagerModules.${name}";
    imports = [ module ];
  };

  sharedModule = mkHomeModule "shared" (
    import ./shared {
      inherit
        self
        devkit
        flake-catalog
        agentsLib
        repoRoot
        ;
    }
  );

  individualHomeModules = {
    shared = sharedModule;

    claude-code = mkHomeModule "claude-code" (
      import ./claude-code {
        inherit
          llm-agents
          flake-catalog
          agentsLib
          repoRoot
          sharedModule
          ;
      }
    );

    codex = mkHomeModule "codex" (
      import ./codex {
        inherit
          devkit
          llm-agents
          flake-catalog
          agentsLib
          repoRoot
          sharedModule
          ;
      }
    );

    agy = mkHomeModule "agy" (
      import ./agy {
        inherit
          devkit
          llm-agents
          flake-catalog
          agentsLib
          repoRoot
          sharedModule
          ;
      }
    );

    omp = mkHomeModule "omp" (
      import ./omp {
        inherit
          llm-agents
          flake-catalog
          agentsLib
          repoRoot
          sharedModule
          ;
      }
    );

    oxide-code = mkHomeModule "oxide-code" (
      import ./oxide-code {
        inherit
          flake-catalog
          agentsLib
          sharedModule
          ;
      }
    );

    acp = mkHomeModule "acp" (
      import ./acp {
        inherit
          self
          llm-agents
          flake-catalog
          agentsLib
          sharedModule
          ;
      }
    );

    activity-report = mkHomeModule "activity-report" (
      import ./activity-report.nix {
        inherit flake-catalog sharedModule;
      }
    );

    agent-memory = mkHomeModule "agent-memory" (
      import ./agent-memory.nix {
        inherit flake-catalog sharedModule;
      }
    );

    agent-project-move = mkHomeModule "agent-project-move" (
      import ./agent-project-move.nix {
        inherit flake-catalog sharedModule;
      }
    );

    ccusage = mkHomeModule "ccusage" (
      import ./ccusage.nix {
        inherit llm-agents agentsLib sharedModule;
      }
    );

    ctx7 = mkHomeModule "ctx7" (
      import ./ctx7.nix {
        inherit nixpkgs-unstable agentsLib sharedModule;
      }
    );

    t3code = mkHomeModule "t3code" (
      import ./t3code {
        inherit
          nixpkgs-unstable
          devkit
          agentsLib
          repoRoot
          sharedModule
          ;
      }
    );

    workmux = mkHomeModule "workmux" (
      import ./workmux.nix {
        inherit llm-agents sharedModule;
      }
    );
  };
in
individualHomeModules
// {
  default = mkHomeModule "default" {
    imports = builtins.attrValues individualHomeModules;
  };
}
