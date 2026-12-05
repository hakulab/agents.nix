# ==================================================================================================
# Claude Code Hooks
# ==================================================================================================

{
  pkgs,
  lib,
  agentsLib,
  resolved,
  scriptsDir,
  workmuxPackage,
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
  autoDream = import ./auto-dream.nix {
    inherit
      pkgs
      lib
      agentsLib
      scriptsDir
      ;
    inherit (sharedHooks) mkNuHook timeouts;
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
      autoDream
      teammateIdle
    ]
    ++ worktree
  );

  projectNotify = resolved.notify.mkProjectNotifyScript;

  ownEvents = import ./notify.nix {
    inherit projectNotify;
  };
in
{
  events = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    ownEvents
  ];

  inherit (installed) dataFiles;
}
