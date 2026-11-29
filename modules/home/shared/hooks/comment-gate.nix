# ==================================================================================================
# Comment-Gate Hook (Claude Code / Codex)
# ==================================================================================================

{
  scriptsDir,
  mkNuHook,
  commentGateCheck,
  patchInput,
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
    script = scriptsDir + "/shared/hooks/comment-gate/comment-gate.nu";
    config = {
      inherit commentGateCheck patchInput;
    };
  };
}
