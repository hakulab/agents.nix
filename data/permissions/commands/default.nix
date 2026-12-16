# ==================================================================================================
# Allowed Commands
# ==================================================================================================
# No argument of an allowed command may choose a program for it to run, since no gate sees it.
# ==================================================================================================

{
  lib,
}:

let
  domains = [
    "containers"
    "dev"
    "filesystem"
    "forge"
    "git"
    "macos"
    "memory"
    "network"
    "nix"
    "shell"
    "system"
    "systemd"
    "text"
  ];

  byDomain = lib.genAttrs domains (
    name:
    let
      raw = import ./${name}.nix;
    in
    {
      readOnly = raw.readOnly or [ ];
      mutating = raw.mutating or [ ];
    }
  );

  collect = field: lib.concatMap (name: byDomain.${name}.${field}) domains;
in
{
  inherit byDomain;

  # Inspects local or remote state without modifying files, system state, or remotes (caches aside).
  readOnly = collect "readOnly";

  # Modifies local or system state, or may expose secrets and logs, so write-gated clients only.
  mutating = collect "mutating";
}
