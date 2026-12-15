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

  mkEventHook = event: [
    {
      hooks = [
        {
          type = "command";
          command = "${agentMemory} hook claude --event ${event}";
          timeout = timeouts.tool;
          statusMessage = "Checking memory consolidation";
        }
      ];
    }
  ];
in
{
  SessionStart = mkEventHook "session-start";
  SessionEnd = mkEventHook "session-end";
}
