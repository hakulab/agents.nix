# agents.nix

[![CI](https://github.com/hakulab/agents.nix/actions/workflows/ci.yml/badge.svg)](https://github.com/hakulab/agents.nix/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![WakaTime coding time for agents.nix](https://wakatime.com/badge/user/f4a35a1f-0e29-4093-a647-e66aad164737/project/ea3cd142-c1be-4e0d-8445-aaa205befa77.svg)

Declarative Nix, Home Manager, and nix-darwin modules for coding agents, MCP servers, hooks, and skills on Linux (`x86_64-linux`, `aarch64-linux`) and macOS (`aarch64-darwin`).

## Quickstart

Add `agents-nix` to your flake inputs, import `agents-nix.homeManagerModules.default` (or an individual module from `homeManagerModules`), and enable the clients you use:

- Every assistant and peripheral tool is disabled by default.
- Companion modules (`agent-memory`, `workmux`) auto-enable once any harness is enabled.
- Individual modules import `homeManagerModules.shared` with deduplication.
- On macOS with nix-darwin, import `agents-nix.darwinModules.default` alongside `homebrew.enable = true` to manage desktop apps and computer-use tools declaratively.

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agents-nix = {
      url = "github:hakulab/agents.nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      agents-nix,
      ...
    }:
    {
      homeConfigurations.dev = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        modules = [
          agents-nix.homeManagerModules.default
          {
            home = {
              username = "dev";
              homeDirectory = "/home/dev";
              stateVersion = "26.11";
            };

            agents.claude-code.enable = true;
          }
        ];
      };
    };
}
```

## Configuration

- **Secrets**: Supply each secret as a runtime file path string (literal environment values and HTTP headers are written to the Nix store).
- **Profiles**: Select a client's default profile from `config.agents.resolved.clientProfiles.<client>`, which applies that client's allowlists and API restrictions before generating config files.

## Layout

| Path                                 | Contents                                                            |
| ------------------------------------ | ------------------------------------------------------------------- |
| [`flake.nix`](flake.nix)             | Exported flake outputs                                              |
| [`modules/home/`](modules/home/)     | Home Manager modules and option definitions                         |
| [`modules/darwin/`](modules/darwin/) | nix-darwin modules for macOS desktop apps and computer-use tools    |
| [`packages/`](packages/)             | Companion packages                                                  |
| [`assets/`](assets/)                 | Plain prompt, instruction, and skill files (expanded at build time) |
| [`scripts/`](scripts/)               | Helper scripts wrapped at build time                                |

## Cache

Input flakes' `nixConfig` is not inherited. Configure the binary cache in your root flake (or under `nix.settings` for NixOS / nix-darwin according to your host's trust policy):

```nix
nixConfig = {
  extra-substituters = [ "https://cache.hakula.xyz" ];
  extra-trusted-public-keys = [
    "cache.hakula.xyz-1:QIKkBVb7KTMrX5owSjNM4cPF5qn7BmOqopdKbSfMHe0="
  ];
};
```

## Documentation

- [`docs/agent-company.md`](docs/agent-company.md): Multi-agent architecture, recommended stack, and model tiering overview.
- [`AGENTS.md`](AGENTS.md): Contributor rules and verification commands.
- [`RELEASING.md`](RELEASING.md): Release contract.

## License

Copyright (c) 2026 [Hakula](https://hakula.xyz). Licensed under the [MIT License](LICENSE).
