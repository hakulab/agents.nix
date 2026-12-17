# ==================================================================================================
# Oxide Code Workmux Hooks
# ==================================================================================================

{
  lib,
  scriptsDir,
  mkNuHook,
  timeouts,
}:

{
  promptWait = {
    event = "PromptWait";
    type = "command";
    command = mkNuHook {
      slug = "workmux-prompt-wait";
      script = lib.path.append scriptsDir "oxide-code/hooks/workmux-prompt-wait/workmux-prompt-wait.nu";
    };
    timeout = timeouts.tool;
  };

  entries = [
    {
      event = "SessionStart";
      command = [
        "workmux"
        "register-agent"
      ];
    }
    {
      event = "UserPromptSubmit";
      command = [
        "workmux"
        "set-window-status"
        "working"
      ];
    }
    {
      event = "PostToolUse";
      command = [
        "workmux"
        "set-window-status"
        "working"
      ];
    }
    {
      event = "SubagentStop";
      command = [
        "workmux"
        "set-window-status"
        "working"
      ];
    }
    {
      event = "Stop";
      command = [
        "workmux"
        "set-window-status"
        "done"
      ];
    }
  ];
}
