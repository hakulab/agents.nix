# ==================================================================================================
# Codex Hooks
# ==================================================================================================

{
  lib,
  resolved,
  scriptsDir,
}:

let
  sharedHooks = resolved.mkHooks {
    assistant = "codex";
    toolClasses = {
      fileWrite = [
        "Edit"
        "Write"
        "^apply_patch$"
      ];
    };
  };

  compactContext = import ./compact-context.nix {
    inherit scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
  };

  installed = sharedHooks.install [
    sharedHooks.hooks.autoFormat
    sharedHooks.hooks.commentGate
    compactContext
  ];

  workmuxEvents = import ./workmux.nix;

  agentMemoryEvents = import ./agent-memory.nix {
    inherit (sharedHooks) timeouts;
  };
in
{
  events = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    workmuxEvents
    agentMemoryEvents
  ];

  inherit (installed) dataFiles;
}
