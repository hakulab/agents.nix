# ==================================================================================================
# Claude Code Hooks
# ==================================================================================================

{
  pkgs,
  lib,
  resolved,
  scriptsDir,
  workmuxPackage,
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
  commentGate = import ./comment-gate.nix {
    inherit lib scriptsDir;
    inherit (sharedHooks) mkNuHook timeouts;
    inherit (sharedHooks.tools) commentGateCheck;
  };

  completeness = import ./completeness.nix {
    inherit scriptsDir;
    inherit (sharedHooks) readPrompt timeouts;
  };

  teammateIdle = import ./teammate-idle.nix {
    inherit scriptsDir;
    inherit (sharedHooks) mkNuHook;
  };

  worktree = import ./worktree.nix {
    inherit pkgs scriptsDir;
    inherit (sharedHooks) mkNuHook;
    inherit workmuxPackage;
  };

  # ------------------------------------------------------------------------------------------------
  # Event assembly
  # ------------------------------------------------------------------------------------------------
  installed = sharedHooks.install (
    [
      sharedHooks.hooks.autoFormat
      commentGate
      completeness
      teammateIdle
    ]
    ++ worktree
  );

  projectNotify = resolved.notify.mkProjectNotifyScript;

  ownEvents = import ./notify.nix {
    inherit projectNotify;
  };

  agentMemoryEvents = import ./agent-memory.nix {
    inherit lib agentMemoryPackage;
    inherit (sharedHooks) timeouts;
  };
in
{
  events = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    ownEvents
    agentMemoryEvents
  ];

  inherit (installed) dataFiles;
}
