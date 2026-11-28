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

  # Reads local or remote state. No flag writes files or changes remote or system state, and cache
  # writes don't count.
  readOnly = collect "readOnly";

  # May write files, change system state, or print credentials, container environments and logs,
  # or the system journal, so only Claude Code renders these.
  mutating = collect "mutating";

  # Subset of `readOnly` safe to allow outside a terminal sandbox.
  sandboxSafe = collect "sandboxSafe";
}
