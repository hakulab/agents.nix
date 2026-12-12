# ==================================================================================================
# agents.nix Flake
# ==================================================================================================

{
  description = "Nix packages, Home Manager, and nix-darwin modules for coding agents";

  nixConfig = {
    extra-substituters = [ "https://cache.hakula.xyz" ];
    extra-trusted-public-keys = [
      "cache.hakula.xyz-1:QIKkBVb7KTMrX5owSjNM4cPF5qn7BmOqopdKbSfMHe0="
    ];
  };

  # ------------------------------------------------------------------------------------------------
  # Inputs
  # ------------------------------------------------------------------------------------------------
  inputs = {
    # ----------------------------------------------------------------------------------------------
    # Nixpkgs
    # ----------------------------------------------------------------------------------------------
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    # ----------------------------------------------------------------------------------------------
    # System frameworks
    # ----------------------------------------------------------------------------------------------
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # ----------------------------------------------------------------------------------------------
    # Development tools
    # ----------------------------------------------------------------------------------------------
    devkit = {
      url = "github:hakulab/devkit/v7";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        nixpkgs-unstable.follows = "nixpkgs-unstable";
      };
    };

    # ----------------------------------------------------------------------------------------------
    # Agent packages
    # ----------------------------------------------------------------------------------------------
    llm-agents.url = "github:numtide/llm-agents.nix";
    activity-report.url = "github:hakulab/activity-report";
    agent-project-move.url = "github:hakulab/agent-project-move";
    oxide-code.url = "github:hakulab/oxide-code";
    statusline.url = "github:hakulab/statusline";
  };

  # ------------------------------------------------------------------------------------------------
  # Outputs
  # ------------------------------------------------------------------------------------------------
  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      devkit,
      llm-agents,
      activity-report,
      agent-project-move,
      oxide-code,
      statusline,
    }:
    let
      agentsLib = import ./lib {
        inherit (nixpkgs) lib;
        repoRoot = ./.;
      };

      # Pull Playwright from nixpkgs-unstable because Chrome DevTools MCP tracks latest npm and
      # requires current stable Chrome, while stable nixpkgs freezes Chromium.
      playwrightDriverFor = system: nixpkgs-unstable.legacyPackages.${system}.playwright-driver;

      darwinModules = import ./modules/darwin {
        inherit self;
      };

      homeManagerModules = import ./modules/home {
        inherit
          self
          nixpkgs-unstable
          devkit
          llm-agents
          activity-report
          agent-project-move
          oxide-code
          statusline
          agentsLib
          ;
        repoRoot = ./.;
      };
    in
    {
      lib = agentsLib;
      inherit darwinModules homeManagerModules;

      overlays.default =
        final: _:
        import ./packages {
          pkgs = final;
          dk = devkit.lib.mkLib final;
          playwrightDriver = playwrightDriverFor final.stdenv.hostPlatform.system;
        };
    }
    // devkit.lib.eachSystem devkit.lib.systems (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        dk = devkit.lib.mkLib pkgs;

        preCommit = dk.preCommit {
          src = ./.;
          hooks = {
            doctoc.enable = true;
            lychee = {
              enable = true;
              settings.flags = "--offline --exclude '@(docsDir|devkitSource)@'";
            };
            markdownlint-cli2.settings.configPath = "";
            nu-check = {
              enable = true;
              settings.libDirs = [ dk.nuLib ];
            };
            prettier.enable = true;
            shellcheck.enable = true;
            shfmt.enable = true;
            taplo.enable = true;
          };
        };

        packages = import ./packages {
          inherit pkgs dk;
          playwrightDriver = playwrightDriverFor system;
        };
      in
      {
        # ------------------------------------------------------------------------------------------
        # Dev shell
        # ------------------------------------------------------------------------------------------
        devShells.default = pkgs.mkShell {
          name = "agents-nix-dev";
          packages = [
            dk.nushell
            dk.nu-test
            pkgs.bun
          ];
          inputsFrom = [
            preCommit
          ];
          NU_LIB_DIRS = "${dk.nuLib}";
        };

        # ------------------------------------------------------------------------------------------
        # Packages
        # ------------------------------------------------------------------------------------------
        inherit packages;

        # ------------------------------------------------------------------------------------------
        # Checks
        # ------------------------------------------------------------------------------------------
        checks =
          packages
          // import ./tests {
            inherit pkgs;
            inherit (nixpkgs) lib;
            inherit
              dk
              home-manager
              agentsLib
              darwinModules
              homeManagerModules
              ;
            darwinPkgs = nixpkgs.legacyPackages.aarch64-darwin;
            repoRoot = ./.;
          };

        # ------------------------------------------------------------------------------------------
        # Formatter
        # ------------------------------------------------------------------------------------------
        formatter = pkgs.nixfmt-tree;
      }
    );
}
