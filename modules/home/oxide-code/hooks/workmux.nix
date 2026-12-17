# ==================================================================================================
# Oxide Code Workmux Hooks
# ==================================================================================================

[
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
    event = "PromptWait";
    matchers = [ "permission_confirm" ];
    command = [
      "workmux"
      "set-window-status"
      "waiting"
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
]
