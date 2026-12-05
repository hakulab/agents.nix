# ==================================================================================================
# Codex Workmux Hooks
# ==================================================================================================

let
  mkCommandHook = command: [
    {
      hooks = [
        {
          type = "command";
          inherit command;
        }
      ];
    }
  ];
in
# Mirror upstream resources/codex/hooks/workmux-status.json to avoid IFD.
{
  SessionStart = [
    {
      matcher = "startup|resume|clear";
      hooks = [
        {
          type = "command";
          command = "workmux register-agent";
        }
      ];
    }
  ];

  UserPromptSubmit = mkCommandHook "workmux set-window-status working";
  PermissionRequest = mkCommandHook "workmux set-window-status waiting";
  PostToolUse = mkCommandHook "workmux set-window-status working";
  SubagentStart = mkCommandHook "workmux set-window-status working";
  SubagentStop = mkCommandHook "workmux set-window-status working";
  Stop = mkCommandHook "workmux set-window-status done";
}
