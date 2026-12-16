# agents.nix

[![CI](https://github.com/hakulab/agents.nix/actions/workflows/ci.yml/badge.svg)](https://github.com/hakulab/agents.nix/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![WakaTime coding time for agents.nix](https://wakatime.com/badge/user/f4a35a1f-0e29-4093-a647-e66aad164737/project/ea3cd142-c1be-4e0d-8445-aaa205befa77.svg)

Declarative Nix, Home Manager, and nix-darwin modules for coding agents, MCP servers, hooks, and skills on Linux (`x86_64-linux`, `aarch64-linux`) and macOS (`aarch64-darwin`).

## Quickstart

Add `agents-nix` to your flake inputs, import `agents-nix.homeManagerModules.default` (or an individual module from `homeManagerModules`), and enable the clients you use. Every assistant and peripheral tool is disabled by default, companion modules (`agent-memory`, `workmux`) auto-enable once any harness is enabled, and every individual module imports `homeManagerModules.shared` with deduplication. On macOS with nix-darwin, import `agents-nix.darwinModules.default` alongside `homebrew.enable = true` to manage desktop apps and computer-use tools declaratively.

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

Supply each secret as a runtime file path string, such as `"/run/secrets/api-key"`. Literal environment values and HTTP headers in your Nix configuration are written to the Nix store.

For clients that support authentication profiles, use `config.agents.resolved.clientProfiles.<client>` to select a default profile. The read-only map applies the client's allowlists and API restrictions before generating client-specific files.

See [`flake.nix`](flake.nix) for exported outputs, [`modules/home/`](modules/home/) and [`modules/darwin/`](modules/darwin/) for available modules and option definitions, and [`packages/`](packages/) for companion packages. Prompts, instructions, skills, and helper scripts live as plain files under [`assets/`](assets/) and [`scripts/`](scripts/) for browsing or adapting outside Nix, while the Nix modules expand `@placeholder@` tokens and wrap scripts at build time.

## Cache

Input flakes' `nixConfig` is not inherited. Configure the binary cache in your root flake:

```nix
nixConfig = {
  extra-substituters = [ "https://cache.hakula.xyz" ];
  extra-trusted-public-keys = [
    "cache.hakula.xyz-1:QIKkBVb7KTMrX5owSjNM4cPF5qn7BmOqopdKbSfMHe0="
  ];
};
```

For NixOS or nix-darwin, place the same settings under `nix.settings` according to your host's trust policy.

## Documentation

See [`docs/agent-company.md`](docs/agent-company.md) for the multi-agent architecture, recommended stack, and model tiering overview.

## Development

See [`AGENTS.md`](AGENTS.md) for contributor rules and verification commands, and [`RELEASING.md`](RELEASING.md) for the release contract.

## License

Copyright (c) 2026 [Hakula](https://hakula.xyz). Licensed under the [MIT License](LICENSE).
