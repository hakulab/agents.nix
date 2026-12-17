# ==================================================================================================
# Oxide Code Auto-Format Hook
# ==================================================================================================

{
  lib,
  scriptsDir,
  mkNuHook,
  fileFormatter,
  timeouts,
}:

{
  event = "PostToolUse";
  type = "command";
  tools = [ "fileWrite" ];
  timeout = timeouts.postEdit;
  command = mkNuHook {
    slug = "auto-format";
    script = lib.path.append scriptsDir "oxide-code/hooks/auto-format/auto-format.nu";
    libDirs = [ (lib.path.append scriptsDir "shared/hooks/lib") ];
    config = {
      inherit fileFormatter;
    };
  };
}
