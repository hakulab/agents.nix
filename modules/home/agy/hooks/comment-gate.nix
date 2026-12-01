# ==================================================================================================
# Antigravity CLI Comment-Gate Hook
# ==================================================================================================

{
  scriptsDir,
  mkNuHook,
  commentGateCheck,
  timeouts,
}:

# Antigravity CLI's PostToolUse expects `{}` and ignores additionalContext, so commentGate runs on
# PreToolUse where it can reject flagged comments with a reason.
{
  event = "PreToolUse";
  type = "command";
  tools = [ "fileWrite" ];
  usesModelCall = true;
  timeout = timeouts.modelCall + timeouts.modelMargin;
  command = mkNuHook {
    slug = "comment-gate";
    script = scriptsDir + "/agy/hooks/comment-gate/comment-gate.nu";
    config = {
      inherit commentGateCheck;
    };
  };
}
