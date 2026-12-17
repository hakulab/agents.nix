# ==================================================================================================
# Auto-Format Hook
# ==================================================================================================

{
  lib,
  scriptsDir,
  mkNuHook,
  fileFormatter,
  patchInput,
  timeouts,
}:

{
  event = "PostToolUse";
  type = "command";
  tools = [ "fileWrite" ];
  timeout = timeouts.postEdit;
  statusMessage = "Formatting edited files";
  command = mkNuHook {
    slug = "auto-format";
    script = lib.path.append scriptsDir "shared/hooks/auto-format/auto-format.nu";
    libDirs = [ (lib.path.append scriptsDir "shared/hooks/lib") ];
    config = {
      inherit fileFormatter patchInput;
    };
  };
}
