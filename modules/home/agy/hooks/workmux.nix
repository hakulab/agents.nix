# ==================================================================================================
# Antigravity CLI Workmux Hooks
# ==================================================================================================

let
  mkCommandHook = command: [
    {
      type = "command";
      command = "${command} >/dev/null && printf '{}'";
    }
  ];
in
{
  SessionStart = mkCommandHook "workmux register-agent";
  PreInvocation = mkCommandHook "workmux set-window-status working";
  Stop = mkCommandHook "workmux set-window-status done";
}
