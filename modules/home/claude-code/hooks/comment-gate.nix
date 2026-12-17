# ==================================================================================================
# Claude Code Comment-Gate Hook
# ==================================================================================================

{
  lib,
  scriptsDir,
  mkNuHook,
  commentGateCheck,
  timeouts,
}:

{
  event = "PostToolUse";
  type = "command";
  tools = [ "fileWrite" ];
  usesModelCall = true;
  timeout = timeouts.modelCall + timeouts.modelMargin;
  statusMessage = "Checking comments";
  command = mkNuHook {
    slug = "comment-gate";
    script = lib.path.append scriptsDir "claude-code/hooks/comment-gate/comment-gate.nu";
    config = {
      inherit commentGateCheck;
    };
  };
}
