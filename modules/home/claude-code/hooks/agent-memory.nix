# ==================================================================================================
# Claude Code Agent Memory Hooks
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
      statusMessage,
    }:
    [
      {
        hooks = [
          {
            type = "command";
            command = "${agentMemory} hook claude --event ${event}";
            timeout = timeouts.tool;
            inherit statusMessage;
          }
        ];
      }
    ];
in
{
  SessionStart = mkEventHook {
    event = "session-start";
    statusMessage = "Checking memory consolidation";
  };

  SessionEnd = mkEventHook {
    event = "session-end";
    statusMessage = "Recording session memory";
  };
}
