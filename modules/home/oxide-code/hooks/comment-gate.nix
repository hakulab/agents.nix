# ==================================================================================================
# Oxide Code Comment-Gate Hook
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
  command = mkNuHook {
    slug = "comment-gate";
    script = lib.path.append scriptsDir "oxide-code/hooks/comment-gate/comment-gate.nu";
    libDirs = [ (lib.path.append scriptsDir "shared/hooks/lib") ];
    config = {
      inherit commentGateCheck;
    };
  };
}
