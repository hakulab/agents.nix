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
      skillGateExtra = [
        "MultiEdit"
        "Agent"
      ];
    };
  };

  projectNotify = resolved.notify.mkProjectNotifyScript;

  # ------------------------------------------------------------------------------------------------
  # Assistant-specific hooks
  # ------------------------------------------------------------------------------------------------
  autoFormat = sharedHooks.mkAutoFormat { };

  commentGate = sharedHooks.mkCommentGate { };

  completeness = import ./completeness.nix {
    inherit scriptsDir;
    inherit (sharedHooks) readPrompt timeouts;
  };

  notify = import ./notify.nix {
    inherit lib scriptsDir;
    inherit (sharedHooks) mkNuHook;
    inherit projectNotify;
  };

  skillGate = sharedHooks.mkSkillGate {
    configFile = resolved.skillGateConfigs.claude;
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
      autoFormat
      commentGate
      completeness
      notify.stop
      skillGate
      teammateIdle
    ]
    ++ worktree
  );

  agentMemoryEvents = import ./agent-memory.nix {
    inherit lib agentMemoryPackage;
    inherit (sharedHooks) timeouts;
  };
in
{
  events = lib.zipAttrsWith (_: lib.concatLists) [
    installed.events
    notify.events
    agentMemoryEvents
  ];

  inherit (installed) dataFiles;
}
