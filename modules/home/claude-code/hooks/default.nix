# ==================================================================================================
# Claude Code Hooks
# ==================================================================================================

{
  pkgs,
  lib,
  resolved,
  scriptsDir,
  workmuxPackage,
  agentMemoryEnabled,
  agentMemoryPackage,
}:

let
  sharedHooks = resolved.mkHooks {
    assistant = "claude-code";
    toolClasses = {
      fileWrite = [
        "Edit"
        "Write"
      ];
    };
  };

  # ------------------------------------------------------------------------------------------------
  # Assistant-specific hooks
  # ------------------------------------------------------------------------------------------------
  completeness = import ./completeness.nix {
    inherit scriptsDir;
    inherit (sharedHooks) readPrompt timeouts;
  };

  teammateIdle = import ./teammate-idle.nix {
    inherit scriptsDir;
    inherit (sharedHooks) mkNuHook;
  };

  worktree = import ./worktree.nix {
    inherit pkgs scriptsDir workmuxPackage;
    inherit (sharedHooks) mkNuHook;
  };

  # ------------------------------------------------------------------------------------------------
  # Installed hooks and notification events
  # ------------------------------------------------------------------------------------------------
  installed = sharedHooks.install (
    [
      sharedHooks.hooks.autoFormat
      sharedHooks.hooks.commentGate
      completeness
      teammateIdle
    ]
    ++ worktree
  );

  projectNotify = resolved.notify.mkProjectNotifyScript;

  ownEvents = import ./notify.nix {
    inherit projectNotify;
  };

  agentMemoryEvents = lib.optionalAttrs agentMemoryEnabled (
    import ./agent-memory.nix {
      inherit lib agentMemoryPackage;
      inherit (sharedHooks) timeouts;
    }
  );
in
{
  events = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    ownEvents
    agentMemoryEvents
  ];

  inherit (installed) dataFiles;
}
