# ==================================================================================================
# Allowed Commands
# ==================================================================================================

{
  lib,
}:

let
  domains = [
    "filesystem"
    "text"
    "shell"
    "system"
    "systemd"
    "network"
    "macos"
    "git"
    "forge"
    "dev"
    "nix"
    "containers"
  ];

  byDomain = lib.genAttrs domains (
    name:
    let
      raw = import ./${name}.nix;
    in
    {
      readOnly = raw.readOnly or [ ];
      mutating = raw.mutating or [ ];
      sandboxSafe = raw.sandboxSafe or [ ];
    }
  );

  collect = field: lib.concatMap (name: byDomain.${name}.${field}) domains;
in
{
  inherit byDomain;

  # Inspects local or remote state without modifying files, system state, or remotes (caches
  # excluded).
  readOnly = collect "readOnly";

  # Modifies local or system state, or may expose secrets and logs; excluded from clients that
  # auto-allow outside a write-gating layer.
  mutating = collect "mutating";

  # Subset of `readOnly` safe to allow outside a terminal sandbox (such as network-bound forge
  # inspections).
  sandboxSafe = collect "sandboxSafe";
}
