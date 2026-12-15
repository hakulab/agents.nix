# ==================================================================================================
# Codex Agent Memory Hooks
# ==================================================================================================

{
  lib,
  agentMemoryPackage,
  timeouts,
}:

let
  agentMemory = lib.getExe agentMemoryPackage;

  mkEventHook =
    {
      event,
      timeout,
    }:
    [
      {
        hooks = [
          {
            type = "command";
            command = "${agentMemory} hook codex --event ${event}";
            inherit timeout;
          }
        ];
      }
    ];
in
{
  SessionStart = mkEventHook {
    event = "session-start";
    timeout = timeouts.tool;
  };

  # Codex caps session_end hook timeouts at 3 seconds.
  SessionEnd = mkEventHook {
    event = "session-end";
    timeout = 3;
  };
}
