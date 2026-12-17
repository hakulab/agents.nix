# ==================================================================================================
# Comment-Gate Hook (Claude Code / Codex)
# ==================================================================================================

{
  lib,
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
    script = lib.path.append scriptsDir "shared/hooks/comment-gate/comment-gate.nu";
    libDirs = [ (lib.path.append scriptsDir "shared/hooks/lib") ];
    config = {
      inherit commentGateCheck patchInput;
    };
  };
}
